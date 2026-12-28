import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/infrastructure_providers.dart';
import '../app/providers/session_providers.dart';
import '../auth/auth_models.dart';
import '../avatar/avatar_editor_models.dart';
import '../avatar/avatar_setting_flow.dart';
import '../profile/profile_center_notifier.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_center_widgets.dart';
import '../widgets/profile_user_avatar.dart';

/// 个人中心内容：严格按参考图的头像 + 三组资料卡 + 账户操作区排布，
/// 颜色、圆角与字号全部取煤球宠物 token。
class ProfilePersonalCenterContent extends ConsumerStatefulWidget {
  const ProfilePersonalCenterContent({
    required this.userId,
    required this.nickname,
    required this.maskedPhone,
    required this.avatarUrl,
    required this.messages,
    required this.onEditNickname,
    required this.onOpenSecurity,
    required this.onOpenPassword,
    required this.onOpenDeactivation,
    required this.onLogout,
    required this.onShowToast,
    super.key,
  });

  final String userId;
  final String nickname;
  final String maskedPhone;
  final String avatarUrl;
  final ProfileMessageCatalog messages;
  final VoidCallback onEditNickname;
  final VoidCallback onOpenSecurity;
  final VoidCallback onOpenPassword;
  final VoidCallback onOpenDeactivation;
  final VoidCallback onLogout;
  final ValueChanged<String> onShowToast;

  @override
  ConsumerState<ProfilePersonalCenterContent> createState() =>
      _ProfilePersonalCenterContentState();
}

class _ProfilePersonalCenterContentState
    extends ConsumerState<ProfilePersonalCenterContent> {
  bool _pickingAvatar = false;

  ProfileMessageCatalog get _messages => widget.messages;

  @override
  Widget build(BuildContext context) {
    final center = ref.watch(userProfileCenterProvider(widget.userId));
    final accountPhone = ref.watch(accountPhoneProvider);
    final trimmedPhone = accountPhone?.trim() ?? '';
    final phone = trimmedPhone.isNotEmpty ? trimmedPhone : widget.maskedPhone;
    final displayName = widget.nickname.trim().isEmpty
        ? _messages.defaultUserName
        : widget.nickname.trim();
    final userId = widget.userId.trim();
    final email = center.email.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: PetPressable(
            key: const ValueKey('profile-center-avatar'),
            onTap: _pickingAvatar ? null : _pickAvatar,
            semanticLabel: _messages.changeAvatarSemantic,
            borderRadius: ProfileCenterStyle.avatarSize / 2,
            clip: false,
            child: ProfileUserAvatar(
              avatarPath: center.avatarPath,
              avatarUrl: widget.avatarUrl,
              size: ProfileCenterStyle.avatarSize,
              showCameraBadge: true,
              busy: _pickingAvatar,
            ),
          ),
        ),
        const SizedBox(height: ProfileCenterStyle.avatarBottomGap),
        ProfileCenterGroup(
          children: [
            ProfileCenterRow(
              key: const ValueKey('profile-center-nickname'),
              label: _messages.nicknameLabel,
              value: displayName,
              onTap: widget.onEditNickname,
            ),
            ProfileCenterRow(
              key: const ValueKey('profile-center-gender'),
              label: _messages.genderLabel,
              value: _genderLabel(center.gender),
              onTap: () => _chooseGender(center.gender),
            ),
            ProfileCenterRow(
              key: const ValueKey('profile-center-birthday'),
              label: _messages.birthdayLabel,
              value: center.birthday == null
                  ? _messages.notSetLabel
                  : _dateLabel(center.birthday!),
              onTap: () => _chooseBirthday(center.birthday),
            ),
          ],
        ),
        const SizedBox(height: ProfileCenterStyle.groupGap),
        ProfileCenterGroup(
          children: [
            ProfileCenterRow(
              key: const ValueKey('profile-center-user-id'),
              label: _messages.userIdLabel,
              value: userId.isEmpty ? _messages.notSetLabel : userId,
            ),
            ProfileCenterRow(
              key: const ValueKey('profile-center-phone'),
              label: _messages.phoneShortLabel,
              value: phone.isEmpty ? _messages.notSetLabel : phone,
              onTap: widget.onOpenSecurity,
            ),
          ],
        ),
        const SizedBox(height: ProfileCenterStyle.groupGap),
        ProfileCenterGroup(
          children: [
            ProfileCenterRow(
              key: const ValueKey('profile-center-email'),
              label: _messages.emailLabel,
              value: email.isEmpty ? _messages.notSetLabel : email,
              onTap: _editEmail,
            ),
          ],
        ),
        const SizedBox(height: ProfileCenterStyle.hintGap),
        Padding(
          padding: ProfileCenterStyle.hintPadding,
          child: Text(
            _messages.loginAccountHint,
            style: ProfileCenterStyle.hintStyle,
          ),
        ),
        const SizedBox(height: ProfileCenterStyle.sectionGap),
        ProfileCenterGroup(
          children: [
            ProfileCenterRow(
              key: const ValueKey('profile-center-password'),
              label: _messages.changePasswordLabel,
              onTap: widget.onOpenPassword,
            ),
            ProfileCenterRow(
              key: const ValueKey('profile-center-deactivate'),
              label: _messages.deactivationRowLabel,
              onTap: widget.onOpenDeactivation,
            ),
          ],
        ),
        const SizedBox(height: ProfileCenterStyle.logoutGap),
        ProfileCenterLogoutButton(messages: _messages, onTap: widget.onLogout),
      ],
    );
  }

  String _genderLabel(UserGender? gender) => switch (gender) {
    UserGender.male => _messages.userGenderMale,
    UserGender.female => _messages.userGenderFemale,
    UserGender.private => _messages.userGenderPrivate,
    null => _messages.notSetLabel,
  };

  String _dateLabel(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Future<void> _pickAvatar() async {
    if (_pickingAvatar) return;
    setState(() => _pickingAvatar = true);
    try {
      final bytes = await showAvatarSettingFlow(
        context: context,
        ref: ref,
        shape: AvatarEditorShape.circle,
      );
      if (!mounted || bytes == null) return;
      final updated = await ref
          .read(userProfileCenterProvider(widget.userId).notifier)
          .setAvatar(bytes);
      if (!mounted) return;
      widget.onShowToast(
        updated
            ? _messages.avatarUpdatedToast
            : _messages.avatarUpdateFailedToast,
      );
    } on Object {
      if (mounted) widget.onShowToast(_messages.avatarUpdateFailedToast);
    } finally {
      if (mounted) setState(() => _pickingAvatar = false);
    }
  }

  Future<void> _chooseGender(UserGender? current) async {
    final selected = await showModalBottomSheet<UserGender>(
      context: context,
      backgroundColor: ProfileCenterStyle.pageBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ProfileCenterStyle.sheetRadius),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: ProfileCenterStyle.sheetPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _messages.genderLabel,
                  textAlign: TextAlign.center,
                  style: ProfileCenterStyle.sheetTitleStyle,
                ),
                const SizedBox(height: ProfileCenterStyle.sheetTitleGap),
                ProfileCenterGroup(
                  children: [
                    for (final option in UserGender.values)
                      ProfileCenterOptionRow(
                        key: ValueKey('profile-gender-${option.name}'),
                        label: _genderLabel(option),
                        selected: option == current,
                        onTap: () => Navigator.of(sheetContext).pop(option),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    ref
        .read(userProfileCenterProvider(widget.userId).notifier)
        .setGender(selected);
  }

  Future<void> _chooseBirthday(DateTime? current) async {
    final now = ref.read(appClockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final initial =
        current ?? DateTime(today.year - 20, today.month, today.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: _messages.birthdayLabel,
      cancelText: _messages.cancelLabel,
      confirmText: _messages.confirmLabel,
      builder: (dialogContext, child) {
        final theme = Theme.of(dialogContext);
        return Theme(
          data: theme.copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: PetColors.coral),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (selected == null || !mounted) return;
    ref
        .read(userProfileCenterProvider(widget.userId).notifier)
        .setBirthday(selected);
  }

  Future<void> _editEmail() async {
    final initialEmail = ref
        .read(userProfileCenterProvider(widget.userId))
        .email;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) =>
          _EmailEditDialog(messages: _messages, initialEmail: initialEmail),
    );
    if (saved == null || !mounted) return;
    ref.read(userProfileCenterProvider(widget.userId).notifier).setEmail(saved);
    widget.onShowToast(_messages.emailSavedToast);
  }
}

class _EmailEditDialog extends StatefulWidget {
  const _EmailEditDialog({required this.messages, required this.initialEmail});

  final ProfileMessageCatalog messages;
  final String initialEmail;

  @override
  State<_EmailEditDialog> createState() => _EmailEditDialogState();
}

class _EmailEditDialogState extends State<_EmailEditDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialEmail,
  );
  String _errorText = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _controller.text.trim();
    if (raw.isNotEmpty && !AuthInputRules.isEmail(raw)) {
      setState(() => _errorText = widget.messages.emailInvalidToast);
      return;
    }
    Navigator.of(
      context,
    ).pop(raw.isEmpty ? '' : AuthInputRules.normalizeEmail(raw));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: PetColors.surface,
      insetPadding: ProfileCenterStyle.dialogInsetPadding,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ProfileCenterStyle.dialogRadius),
      ),
      child: Padding(
        padding: ProfileCenterStyle.dialogPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.messages.editEmailTitle,
              style: ProfileCenterStyle.dialogTitleStyle,
            ),
            const SizedBox(height: ProfileCenterStyle.dialogGap),
            TextField(
              key: const ValueKey('profile-email-input'),
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: ProfileCenterStyle.inputTextStyle,
              decoration: InputDecoration(
                hintText: widget.messages.emailHint,
                hintStyle: ProfileCenterStyle.inputHintStyle,
                errorText: _errorText.isEmpty ? null : _errorText,
                filled: true,
                fillColor: ProfileCenterStyle.inputFill,
                contentPadding: ProfileCenterStyle.inputPadding,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    ProfileCenterStyle.inputRadius,
                  ),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: ProfileCenterStyle.dialogGap),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    widget.messages.cancelLabel,
                    style: ProfileCenterStyle.dialogActionStyle.copyWith(
                      color: PetColors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: ProfileCenterStyle.dialogActionGap),
                TextButton(
                  key: const ValueKey('profile-email-save'),
                  onPressed: _save,
                  child: Text(
                    widget.messages.confirmLabel,
                    style: ProfileCenterStyle.dialogActionStyle.copyWith(
                      color: PetColors.coralDeep,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 消息通知页内容：只读展示本地系统提醒，进入页面即视为已读。
class ProfileNotificationsContent extends StatelessWidget {
  const ProfileNotificationsContent({required this.messages, super.key});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('profile-notification-security-reminder'),
          padding: ProfileCenterStyle.notificationCardPadding,
          decoration: BoxDecoration(
            color: ProfileCenterStyle.groupFill,
            borderRadius: BorderRadius.circular(ProfileCenterStyle.groupRadius),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: ProfileCenterStyle.notificationIconSize,
                height: ProfileCenterStyle.notificationIconSize,
                decoration: BoxDecoration(
                  color: ProfileCenterStyle.notificationIconFill,
                  borderRadius: BorderRadius.circular(
                    ProfileCenterStyle.notificationIconRadius,
                  ),
                ),
                child: Center(
                  child: MiuixIcon(
                    vector: MiuixIcons.os4.notifications,
                    size: ProfileCenterStyle.notificationGlyphSize,
                    tint: ProfileCenterStyle.notificationIconInk,
                  ),
                ),
              ),
              const SizedBox(width: ProfileCenterStyle.notificationContentGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.systemNotificationLabel,
                      style: ProfileCenterStyle.notificationTagStyle,
                    ),
                    const SizedBox(
                      height: ProfileCenterStyle.notificationBodyGap,
                    ),
                    Text(
                      messages.securityReminderTitle,
                      style: ProfileCenterStyle.notificationTitleStyle,
                    ),
                    const SizedBox(
                      height: ProfileCenterStyle.notificationBodyGap,
                    ),
                    Text(
                      messages.securityReminderBody,
                      style: ProfileCenterStyle.notificationBodyStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ProfileCenterStyle.notificationFooterGap),
        Text(
          messages.noMoreNotifications,
          textAlign: TextAlign.center,
          style: ProfileCenterStyle.notificationFooterStyle,
        ),
      ],
    );
  }
}
