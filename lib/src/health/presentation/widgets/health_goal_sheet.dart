import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../domain/health_goals.dart';
import '../health_messages.dart';
import 'health_common.dart';

/// 三环目标弹窗：活动热量 / 运动距离 / 活动小时数。
Future<HealthGoals?> showHealthRingGoalsSheet({
  required BuildContext context,
  required HealthGoals initial,
  required HealthGoals defaults,
  required HealthMessages messages,
}) {
  return _showHealthGoalSheet<HealthGoals>(
    context: context,
    config: _GoalSheetConfig<HealthGoals>(
      title: messages.goalsTitle,
      subtitle: messages.goalsSubtitle,
      closeLabel: messages.close,
      resetLabel: messages.resetDefaults,
      saveLabel: messages.save,
      icon: LucideIcons.target,
      accent: HealthDashboardColors.move,
      fields: <_GoalFieldSpec>[
        _GoalFieldSpec(
          label: messages.caloriesGoal,
          suffix: messages.kcalUnit,
          initialText: '${initial.calories}',
          defaultText: '${defaults.calories}',
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          validator: (raw) {
            final value = int.tryParse((raw ?? '').trim());
            if (value == null || value < 1 || value > 100000) {
              return messages.invalidCalories;
            }
            return null;
          },
        ),
        _GoalFieldSpec(
          label: messages.distanceGoal,
          suffix: messages.kmUnit,
          initialText: messages.goalDistanceInput(initial.distanceKm),
          defaultText: messages.goalDistanceInput(defaults.distanceKm),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          validator: (raw) {
            final value = _parseDecimal(raw);
            if (value == null || value < 0.1 || value > 1000) {
              return messages.invalidDistance;
            }
            return null;
          },
        ),
        _GoalFieldSpec(
          label: messages.activeHoursGoal,
          suffix: messages.hourUnit,
          initialText: messages.formatGoalHours(initial.activeHours),
          defaultText: messages.formatGoalHours(defaults.activeHours),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          validator: (raw) {
            final value = _parseDecimal(raw);
            if (value == null || value < 0.1 || value > 24) {
              return messages.invalidHours;
            }
            return null;
          },
        ),
      ],
      parse: (values) => HealthGoals(
        calories: int.parse(values[0].trim()),
        distanceKm: _parseDecimal(values[1])!,
        activeHours: _parseDecimal(values[2])!,
      ),
    ),
  );
}

/// 花瓣目标（饮食目标）弹窗：饮水量 / 进食量 / 睡眠。
Future<HealthDietGoals?> showHealthDietGoalsSheet({
  required BuildContext context,
  required HealthDietGoals initial,
  required HealthDietGoals defaults,
  required HealthMessages messages,
}) {
  return _showHealthGoalSheet<HealthDietGoals>(
    context: context,
    config: _GoalSheetConfig<HealthDietGoals>(
      title: messages.dietGoalsTitle,
      subtitle: messages.dietGoalsSubtitle,
      closeLabel: messages.close,
      resetLabel: messages.resetDefaults,
      saveLabel: messages.save,
      icon: LucideIcons.utensils,
      accent: HealthDashboardColors.feeding,
      fields: <_GoalFieldSpec>[
        _GoalFieldSpec(
          label: messages.waterGoal,
          suffix: messages.milliliterUnit,
          initialText: '${initial.waterMl}',
          defaultText: '${defaults.waterMl}',
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          validator: (raw) {
            final value = int.tryParse((raw ?? '').trim());
            if (value == null ||
                value < HealthDietGoals.minWaterMl ||
                value > HealthDietGoals.maxWaterMl) {
              return messages.invalidWater;
            }
            return null;
          },
        ),
        _GoalFieldSpec(
          label: messages.foodGoal,
          suffix: messages.gramUnit,
          initialText: messages.formatFood(initial.foodGrams),
          defaultText: messages.formatFood(defaults.foodGrams),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          validator: (raw) {
            final value = _parseDecimal(raw);
            if (value == null ||
                value < HealthDietGoals.minFoodGrams ||
                value > HealthDietGoals.maxFoodGrams) {
              return messages.invalidFood;
            }
            return null;
          },
        ),
        _GoalFieldSpec(
          label: messages.sleepGoal,
          suffix: messages.hourUnit,
          initialText: messages.formatGoalHours(initial.sleepHours),
          defaultText: messages.formatGoalHours(defaults.sleepHours),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          validator: (raw) {
            final value = _parseDecimal(raw);
            if (value == null ||
                value < HealthDietGoals.minSleepHours ||
                value > HealthDietGoals.maxSleepHours) {
              return messages.invalidHours;
            }
            return null;
          },
        ),
      ],
      parse: (values) => HealthDietGoals(
        waterMl: int.parse(values[0].trim()),
        foodGrams: _parseDecimal(values[1])!,
        sleepHours: _parseDecimal(values[2])!,
      ),
    ),
  );
}

double? _parseDecimal(String? raw) {
  return double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
}

Future<T?> _showHealthGoalSheet<T>({
  required BuildContext context,
  required _GoalSheetConfig<T> config,
}) {
  return showModalBottomSheet<T>(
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
    builder: (context) => _HealthGoalSheet<T>(config: config),
  );
}

final class _GoalFieldSpec {
  const _GoalFieldSpec({
    required this.label,
    required this.suffix,
    required this.initialText,
    required this.defaultText,
    required this.keyboardType,
    required this.inputFormatters,
    required this.validator,
  });

  final String label;
  final String suffix;
  final String initialText;
  final String defaultText;
  final TextInputType keyboardType;
  final List<TextInputFormatter> inputFormatters;
  final FormFieldValidator<String> validator;
}

final class _GoalSheetConfig<T> {
  const _GoalSheetConfig({
    required this.title,
    required this.subtitle,
    required this.closeLabel,
    required this.resetLabel,
    required this.saveLabel,
    required this.icon,
    required this.accent,
    required this.fields,
    required this.parse,
  });

  final String title;
  final String subtitle;
  final String closeLabel;
  final String resetLabel;
  final String saveLabel;
  final IconData icon;
  final Color accent;
  final List<_GoalFieldSpec> fields;
  final T Function(List<String> values) parse;
}

final class _HealthGoalSheet<T> extends StatefulWidget {
  const _HealthGoalSheet({required this.config});

  final _GoalSheetConfig<T> config;

  @override
  State<_HealthGoalSheet<T>> createState() => _HealthGoalSheetState<T>();
}

final class _HealthGoalSheetState<T> extends State<_HealthGoalSheet<T>> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = <TextEditingController>[
      for (final field in widget.config.fields)
        TextEditingController(text: field.initialText),
    ];
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _useDefaults() {
    final fields = widget.config.fields;
    for (var i = 0; i < fields.length; i++) {
      _controllers[i].text = fields[i].defaultText;
    }
    _formKey.currentState?.validate();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final values = <String>[
      for (final controller in _controllers) controller.text,
    ];
    Navigator.of(context).pop(widget.config.parse(values));
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final fields = widget.config.fields;
    final children = <Widget>[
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
              color: healthSoftTint(widget.config.accent),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.config.icon,
              size: 20,
              color: widget.config.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.config.title, style: PetTypography.pageTitle),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: widget.config.closeLabel,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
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
        widget.config.subtitle,
        style: PetTypography.body.copyWith(color: PetColors.textSecondary),
      ),
      const SizedBox(height: 20),
    ];
    for (var i = 0; i < fields.length; i++) {
      if (i > 0) children.add(const SizedBox(height: 16));
      final field = fields[i];
      final isLast = i == fields.length - 1;
      children.add(
        _GoalField(
          label: field.label,
          controller: _controllers[i],
          suffix: field.suffix,
          keyboardType: field.keyboardType,
          inputFormatters: field.inputFormatters,
          validator: field.validator,
          textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
          onSubmitted: isLast ? (_) => _save() : null,
        ),
      );
    }
    children.addAll(<Widget>[
      const SizedBox(height: 22),
      Row(
        children: <Widget>[
          Expanded(
            child: TextButton(
              onPressed: _useDefaults,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(widget.config.resetLabel),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(widget.config.saveLabel),
            ),
          ),
        ],
      ),
    ]);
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
            children: children,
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
