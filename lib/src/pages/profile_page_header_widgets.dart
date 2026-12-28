// 「我的」主页头部组件。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_center_notifier.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import '../widgets/entry_badge_dot.dart';
import '../widgets/pet_pressable.dart';

class ProfileHeaderBar extends ConsumerWidget {
  const ProfileHeaderBar({
    super.key,
    required this.userId,
    required this.messages,
    required this.onNotifications,
  });

  final String userId;
  final ProfileMessageCatalog messages;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasUnread = userId.isEmpty
        ? false
        : ref.watch(
            profileNotificationsProvider(
              userId,
            ).select((state) => state.hasUnread),
          );
    return RepaintBoundary(
      child: SizedBox(
        key: const ValueKey('profile-page-header'),
        height: PetSizes.pageHeaderHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                messages.myProfileTitle,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: ProfileHeaderStyle.titleStyle,
              ),
              SizedBox.square(
                dimension: ProfileHeaderStyle.touchSize,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: PetPressable(
                        key: const ValueKey('profile-notifications-button'),
                        onTap: onNotifications,
                        semanticLabel: messages.notificationsSemantic(
                          hasUnread,
                        ),
                        borderRadius: PetRadius.round,
                        child: Center(
                          child: Image.asset(
                            ProfileHeaderStyle.iconAsset,
                            width: ProfileHeaderStyle.iconSize,
                            height: ProfileHeaderStyle.iconSize,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                    if (hasUnread)
                      const EntryBadgeDot(
                        key: ValueKey('profile-notifications-unread'),
                        top: ProfileHeaderStyle.unreadDotTop,
                        right: ProfileHeaderStyle.unreadDotRight,
                        size: ProfileHeaderStyle.unreadDotSize,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
