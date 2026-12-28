import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_center_notifier.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import 'pet_pressable.dart';
import 'profile_user_avatar.dart';

/// 「我的」页宠物滚动条上方的用户入口。
class ProfileUserHeader extends ConsumerWidget {
  const ProfileUserHeader({
    required this.userId,
    required this.nickname,
    required this.avatarUrl,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final String userId;
  final String nickname;
  final String avatarUrl;
  final ProfileMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatarPath = userId.isEmpty
        ? null
        : ref.watch(
            userProfileCenterProvider(
              userId,
            ).select((state) => state.avatarPath),
          );
    final name = nickname.trim().isEmpty
        ? messages.defaultUserName
        : nickname.trim();
    return PetPressable(
      key: const ValueKey('profile-user-entry'),
      onTap: onTap,
      semanticLabel: messages.personalCenterEntrySemantic(name),
      borderRadius: ProfileUserHeaderStyle.pressRadius,
      child: SizedBox(
        height: ProfileUserHeaderStyle.height,
        child: Row(
          children: [
            ProfileUserAvatar(
              avatarPath: avatarPath,
              avatarUrl: avatarUrl,
              size: ProfileUserHeaderStyle.avatarSize,
            ),
            const SizedBox(width: ProfileUserHeaderStyle.avatarGap),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ProfileUserHeaderStyle.nameStyle,
              ),
            ),
            const SizedBox(width: ProfileUserHeaderStyle.chevronGap),
            MiuixIcon(
              vector: MiuixIcons.os4.chevronForward,
              size: ProfileUserHeaderStyle.chevronSize,
              tint: PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
