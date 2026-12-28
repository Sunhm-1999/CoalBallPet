import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../first_use/first_use_messages.dart';
import '../first_use/pet_profile_completion_messages.dart';
import '../home/home_models.dart';
import '../pet_archive_calendar/care_archive_messages.dart';
import '../pet_archive_calendar/care_archive_models.dart';
import '../pet_archive_calendar/widgets/pet_archive_backdrop.dart';
import '../pet_archive_calendar/widgets/pet_identity_card.dart';
import '../theme/pet_profile_completion_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_avatar_image.dart';
import '../widgets/pet_celebration_confetti.dart';
import '../widgets/pet_completion_pill_button.dart';

/// 「继续完善」全部保存后的证件领取结果页。
///
/// 版式对齐参考图：上方是宠物形象与彩屑，左侧依次是「恭喜！」、宠物名、
/// 「成功领取身份证啦～」，下方复用档案页的「宠物身份证」卡，底部是「好的」。
/// 结果页仍在「继续完善」同一个路由里，点「好的」或系统返回都会把更新后的宠物
/// 交回调用方。
class PetIdentityClaimPage extends StatelessWidget {
  const PetIdentityClaimPage({
    required this.pet,
    required this.messages,
    required this.archiveMessages,
    required this.today,
    required this.onConfirm,
    this.avatarPreview,
    super.key,
  });

  final HomePet pet;
  final FirstUseMessageCatalog messages;
  final PetArchiveCalendarMessages archiveMessages;
  final DateTime today;
  final VoidCallback onConfirm;

  /// 刚选好的本地头像字节；服务端回传的新头像 URL 未到位时先用它保证结果页
  /// 展示的就是用户刚选的照片。
  final Uint8List? avatarPreview;

  String get _fallbackAsset => switch (pet.species) {
    HomePetSpecies.cat => PetAssets.petTypeCatPortrait,
    HomePetSpecies.dog ||
    HomePetSpecies.unknown => PetAssets.petTypeDogPortrait,
  };

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final preview = avatarPreview;
    final networkUrl = pet.avatarUrl?.trim();
    final hasNetworkPhoto = networkUrl != null && networkUrl.isNotEmpty;
    final hasPhoto = preview != null || hasNetworkPhoto;

    final Widget heroImage;
    if (preview != null) {
      heroImage = Image.memory(
        preview,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        cacheWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
        gaplessPlayback: true,
      );
    } else if (hasNetworkPhoto) {
      heroImage = PetAvatarImage(
        imageKey: const ValueKey('pet-identity-claim-avatar-network'),
        asset: _fallbackAsset,
        networkUrl: networkUrl,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        decodeWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
      );
    } else {
      heroImage = Image.asset(
        _fallbackAsset,
        key: const ValueKey('pet-identity-claim-avatar-fallback'),
        fit: BoxFit.contain,
        alignment: Alignment.center,
        cacheWidth: PetProfileCompletionVisuals.avatarDecodeWidth,
      );
    }

    final hero = Semantics(
      image: true,
      label: messages.petAvatarPhotoSemantic,
      child: ExcludeSemantics(
        child: Container(
          width: PetProfileCompletionVisuals.successHeroSize,
          height: PetProfileCompletionVisuals.successHeroSize,
          padding: EdgeInsets.all(
            hasPhoto ? 0 : PetProfileCompletionVisuals.avatarContentInset,
          ),
          decoration: BoxDecoration(
            gradient: PetProfileCompletionVisuals.avatarHaloGradient,
            shape: BoxShape.circle,
            border: Border.all(
              color: PetProfileCompletionVisuals.avatarBorder,
              width: PetProfileCompletionVisuals.avatarBorderWidth,
            ),
            boxShadow: PetProfileCompletionVisuals.avatarHaloShadow,
          ),
          child: ClipOval(child: heroImage),
        ),
      ),
    );

    return Material(
      key: const ValueKey('pet-identity-claim-page'),
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const RepaintBoundary(child: PetArchiveBackdrop()),
          const Positioned.fill(
            child: IgnorePointer(child: PetCelebrationConfetti()),
          ),
          Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: PetProfileCompletionVisuals.contentMaxWidth,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          PetSizes.pageGutter,
                          safe.top + PetSpacing.s6,
                          PetSizes.pageGutter,
                          PetSpacing.s5,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Center(child: hero),
                            const SizedBox(height: PetSpacing.s6),
                            Semantics(
                              header: true,
                              child: Text(
                                messages.petIdentityClaimedTitle,
                                key: const ValueKey('pet-identity-claim-title'),
                                style: PetTypography.display,
                              ),
                            ),
                            const SizedBox(height: PetSpacing.s2),
                            Text(
                              pet.name,
                              key: const ValueKey('pet-identity-claim-name'),
                              style: PetTypography.page,
                            ),
                            const SizedBox(height: PetSpacing.s1),
                            Text(
                              messages.petIdentityClaimedMessage,
                              key: const ValueKey('pet-identity-claim-message'),
                              style: PetTypography.section,
                            ),
                            const SizedBox(height: PetSpacing.s5),
                            PetIdentityCard(
                              pet: pet,
                              messages: archiveMessages,
                              neuter: PetNeuterInfo.unknown,
                              today: today,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  PetSizes.pageGutter,
                  PetSpacing.s3,
                  PetSizes.pageGutter,
                  PetSpacing.s4 + safe.bottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth:
                          PetProfileCompletionVisuals.successActionMaxWidth,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: PetCompletionPillButton(
                        key: const ValueKey('pet-identity-claim-confirm'),
                        label: messages.petIdentityClaimedConfirm,
                        onTap: onConfirm,
                      ),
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
