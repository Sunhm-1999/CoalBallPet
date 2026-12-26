import 'package:flutter/material.dart';

import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/new_user_setup_step.dart';

import '../theme/pet_typography.dart';

class NewUserOnboardingGuide extends StatelessWidget {
  const NewUserOnboardingGuide({
    required this.messages,
    required this.petCreated,
    required this.deviceBound,
    required this.petName,
    required this.onCreatePet,
    required this.onBindDevice,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final bool petCreated;
  final bool deviceBound;
  final String petName;
  final VoidCallback onCreatePet;
  final VoidCallback onBindDevice;

  @override
  Widget build(BuildContext context) {
    // `petName` 是用户输入 / 落库的宠物名（值），只在句子里当主语，不翻译；
    // 为空时用默认昵称（`毛球` / `Furball`）。
    final name = petName.isEmpty ? messages.defaultPetName : petName;
    return Column(
      children: [
        const RepaintBoundary(
          child: MaoqiuButlerOrb(
            key: ValueKey('new-user-orb'),
            animationKeyPrefix: 'new-user-orb',
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          key: const ValueKey('new-user-title'),
          width: double.infinity,
          height: 39.15,
          child: Center(
            child: Text(
              messages.mascotGreeting,
              maxLines: 1,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.page,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          key: const ValueKey('new-user-intro'),
          width: double.infinity,
          height: 18.85,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              messages.onboardingIntro,
              maxLines: 1,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.regular,
                letterSpacing: 0,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        NewUserSetupStep(
          key: const ValueKey('new-user-step-0'),
          index: 1,
          title: petCreated
              ? messages.stepPetCreatedTitle
              : messages.stepCreatePetTitle,
          subtitle: petCreated
              ? messages.stepPetWaitingSubtitle(name)
              : messages.stepCreatePetSubtitle,
          complete: petCreated,
          onTap: onCreatePet,
        ),
        const SizedBox(height: 11),
        NewUserSetupStep(
          key: const ValueKey('new-user-step-1'),
          index: 2,
          title: deviceBound
              ? messages.stepDeviceBoundTitle
              : messages.stepAddDeviceTitle,
          subtitle: deviceBound
              ? messages.stepDeviceConnectedSubtitle
              : messages.stepDeviceConnectHint,
          complete: deviceBound,
          onTap: onBindDevice,
        ),
      ],
    );
  }
}
