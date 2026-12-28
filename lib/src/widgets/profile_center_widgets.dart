import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../theme/profile_center_tokens.dart';
import 'pet_pressable.dart';

class ProfileCenterGroup extends StatelessWidget {
  const ProfileCenterGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: ProfileCenterStyle.groupFill,
        borderRadius: BorderRadius.circular(ProfileCenterStyle.groupRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0)
              const Padding(
                padding: ProfileCenterStyle.dividerPadding,
                child: SizedBox(
                  height: ProfileCenterStyle.dividerThickness,
                  child: ColoredBox(color: ProfileCenterStyle.dividerColor),
                ),
              ),
            children[index],
          ],
        ],
      ),
    );
  }
}

class ProfileCenterRow extends StatelessWidget {
  const ProfileCenterRow({
    required this.label,
    this.value,
    this.onTap,
    this.showChevron,
    super.key,
  });

  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool? showChevron;

  @override
  Widget build(BuildContext context) {
    final chevron = showChevron ?? onTap != null;
    final displayValue = value?.trim() ?? '';
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: ProfileCenterStyle.rowMinHeight,
      ),
      child: Padding(
        padding: ProfileCenterStyle.rowPadding,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProfileCenterStyle.titleStyle,
              ),
            ),
            if (displayValue.isNotEmpty) ...[
              const SizedBox(width: ProfileCenterStyle.valueGap),
              Flexible(
                flex: 5,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: ProfileCenterStyle.valueMaxWidth,
                  ),
                  child: Text(
                    displayValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: ProfileCenterStyle.valueStyle,
                  ),
                ),
              ),
            ],
            if (chevron) ...[
              const SizedBox(width: ProfileCenterStyle.chevronGap),
              MiuixIcon(
                vector: MiuixIcons.os4.chevronForward,
                size: ProfileCenterStyle.chevronSize,
                tint: PetColors.textTertiary,
              ),
            ],
          ],
        ),
      ),
    );

    final tap = onTap;
    if (tap == null) return content;
    return PetPressable(
      onTap: tap,
      semanticLabel: displayValue.isEmpty ? label : '$label，$displayValue',
      borderRadius: 0,
      child: content,
    );
  }
}

class ProfileCenterLogoutButton extends StatelessWidget {
  const ProfileCenterLogoutButton({
    required this.messages,
    required this.onTap,
    super.key,
  });

  final ProfileMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: const ValueKey('profile-center-logout'),
      onTap: onTap,
      semanticLabel: messages.logoutRowLabel,
      borderRadius: ProfileCenterStyle.logoutRadius,
      child: Container(
        height: ProfileCenterStyle.logoutHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ProfileCenterStyle.logoutFill,
          borderRadius: BorderRadius.circular(ProfileCenterStyle.logoutRadius),
        ),
        child: Text(
          messages.logoutRowLabel,
          style: ProfileCenterStyle.logoutTextStyle,
        ),
      ),
    );
  }
}

class ProfileCenterOptionRow extends StatelessWidget {
  const ProfileCenterOptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: ProfileCenterStyle.optionRadius,
      clip: false,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: ProfileCenterStyle.optionMinHeight,
        ),
        padding: ProfileCenterStyle.rowPadding,
        decoration: BoxDecoration(
          color: selected
              ? ProfileCenterStyle.optionSelectedFill
              : PetColors.surface,
          borderRadius: BorderRadius.circular(ProfileCenterStyle.optionRadius),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? ProfileCenterStyle.optionSelectedInk
                      : ProfileCenterStyle.optionInk,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.title,
                  fontWeight: selected
                      ? PetTextWeight.bold
                      : PetTextWeight.regular,
                ),
              ),
            ),
            if (selected)
              MiuixIcon(
                vector: MiuixIcons.basic.check,
                size: ProfileCenterStyle.optionCheckSize,
                tint: ProfileCenterStyle.optionSelectedInk,
              ),
          ],
        ),
      ),
    );
  }
}
