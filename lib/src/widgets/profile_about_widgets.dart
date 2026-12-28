import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_info_providers.dart';
import '../app_info/app_version_info.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import 'profile_support_widgets.dart';

/// 「关于煤球」页：居中商标、版本号、协议入口与底部占位备案信息。
class AboutContent extends ConsumerWidget {
  const AboutContent({
    required this.messages,
    required this.onAgreement,
    required this.onPrivacy,
    super.key,
  });

  final ProfileMessageCatalog messages;
  final VoidCallback onAgreement;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 版本号取本机包版本（`package_info_plus`，见 `appVersionNameProvider`），
    // 读不到时回落兜底常量。
    final versionName =
        ref.watch(appVersionNameProvider).value ?? kFallbackAppVersionName;
    return Column(
      children: [
        const SizedBox(height: ProfileAboutStyle.topGap),
        Container(
          width: ProfileAboutStyle.logoSize,
          height: ProfileAboutStyle.logoSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ProfileAboutStyle.logoRadius),
            boxShadow: PetShadows.card,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ProfileAboutStyle.logoRadius),
            child: Image.asset(
              PetAssets.appIcon,
              fit: BoxFit.cover,
              cacheWidth: 192,
              semanticLabel: messages.appIconSemantic,
            ),
          ),
        ),
        const SizedBox(height: ProfileAboutStyle.logoGap),
        Text(
          versionName,
          textAlign: TextAlign.center,
          style: ProfileAboutStyle.versionStyle,
        ),
        const SizedBox(height: ProfileAboutStyle.cardsGap),
        SizedBox(
          width: double.infinity,
          child: ProfileMenuCard(
            key: const ValueKey('profile-about-legal-card'),
            rows: [
              SupportRow(
                key: const ValueKey('profile-about-agreement'),
                label: messages.userAgreementTitle,
                kind: SupportGlyph.agreement,
                onTap: onAgreement,
              ),
              SupportRow(
                key: const ValueKey('profile-about-privacy'),
                label: messages.privacyPolicyTitle,
                kind: SupportGlyph.privacy,
                onTap: onPrivacy,
              ),
            ],
          ),
        ),
        const Spacer(),
        Text(
          messages.aboutIcpMock,
          textAlign: TextAlign.center,
          style: ProfileAboutStyle.icpStyle,
        ),
        const SizedBox(height: ProfileAboutStyle.footerLineGap),
        Text(
          messages.aboutCopyrightNotice,
          textAlign: TextAlign.center,
          style: ProfileAboutStyle.copyrightStyle,
        ),
      ],
    );
  }
}
