import 'package:flutter/material.dart';

import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import 'profile_settings_widgets.dart';

/// 「我的」页的账户入口卡：四项账户动作收在一张独立卡片里。
///
/// 不再保留独立的账户设置页，点击这里直接进入对应的编辑弹窗或二级页面。
class ProfileAccountCard extends StatelessWidget {
  const ProfileAccountCard({
    required this.messages,
    required this.nickname,
    required this.onEditNickname,
    required this.onSecurity,
    required this.onDeactivation,
    required this.onLogout,
    super.key,
  });

  final ProfileMessageCatalog messages;
  final String nickname;
  final VoidCallback onEditNickname;
  final VoidCallback onSecurity;
  final VoidCallback onDeactivation;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: messages.accountSettingsSemantic,
      child: ProfileSettingsGroup(
        key: const ValueKey('profile-account-card'),
        children: [
          ProfileSettingsTile(
            key: const ValueKey('profile-edit-name'),
            leading: const ProfileSettingsStickerIcon(
              PetAssets.profileEditNicknameIcon,
            ),
            title: messages.editNicknameTitle,
            value: nickname,
            showChevron: false,
            onTap: onEditNickname,
            semanticLabel: nickname.isEmpty
                ? messages.editNicknameTitle
                : '${messages.editNicknameTitle}，$nickname',
          ),
          ProfileSettingsTile(
            key: const ValueKey('profile-open-security'),
            leading: const ProfileSettingsStickerIcon(
              PetAssets.profileSecurityIcon,
            ),
            title: messages.accountSecurityLabel,
            showChevron: false,
            onTap: onSecurity,
            semanticLabel: messages.accountSecurityLabel,
          ),
          ProfileSettingsTile(
            key: const ValueKey('profile-deactivate-account'),
            leading: const ProfileSettingsStickerIcon(
              PetAssets.profileDeactivateIcon,
            ),
            title: messages.deactivationRowLabel,
            danger: true,
            showChevron: false,
            onTap: onDeactivation,
            semanticLabel: messages.deactivationRowLabel,
          ),
          ProfileSettingsTile(
            key: const ValueKey('profile-logout'),
            leading: const ProfileSettingsStickerIcon(
              PetAssets.profileLogoutIcon,
            ),
            title: messages.logoutRowLabel,
            danger: true,
            showChevron: false,
            onTap: onLogout,
            semanticLabel: messages.logoutRowLabel,
          ),
        ],
      ),
    );
  }
}
