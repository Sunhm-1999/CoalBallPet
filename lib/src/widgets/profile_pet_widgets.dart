import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../data/pet_demo_data.dart';
import '../data/pet_sex.dart';
import '../theme/avatar_editor_tokens.dart';
import '../theme/pet_tokens.dart';
import 'pet_gender.dart';
import 'pet_network_image.dart';

const _profileSamoyedPortrait = 'assets/pet_app/profile-about-samoyed.png';
const _profileGoldenShadedPortrait = 'assets/pet_app/pet-golden-shaded.png';

/// 宠物头像「签名 URL 续签」下传（宠物头像的 `avatarUrl` 是服务端短期签名地址，
/// 过期后取图失败会回退默认图，且展示侧不会自行重试）：
///
/// - `onLoadError`：取图失败冒泡给页面 —— 由页面决定是否静默重拉一次宠物列表
///   换新签名（注意回调在 build 期触发，实现方不得同步写 provider/setState）；
/// - `token`：续签代数。服务端重签后 URL 字符串若恰好相同，仅靠换 URL 不会让
///   展示侧重新取图，页面递增 token 即可强制重取。
///
/// 不传（null）的调用处与既有行为完全一致——该能力是可选的，不是所有头像都必须续签。
typedef PetAvatarRenewal = ({int token, ValueChanged<Object> onLoadError});

String profilePortraitFor(PetDemoProfile pet) => switch (pet.image) {
  PetAssets.petSamoyed => _profileSamoyedPortrait,
  PetAssets.petCat => _profileGoldenShadedPortrait,
  _ => pet.image,
};

class ProfilePetAvatar extends StatelessWidget {
  const ProfilePetAvatar({
    required this.image,
    this.networkImageUrl,
    required this.sex,
    this.sexKey,
    required this.size,
    required this.radius,
    required this.badgeSize,
    required this.badgeOffset,
    this.framed = true,
    this.renewal,
    this.language = AppLanguage.chinese,
    this.imageBytes,
    this.showEditBadge = false,
    super.key,
  });

  final String image;
  final String? networkImageUrl;

  /// 尚未保存的本地头像预览。非空时优先于网络地址与默认图展示。
  final Uint8List? imageBytes;
  final PetSex sex;
  final Key? sexKey;
  final double size;
  final double radius;
  final double badgeSize;
  final double badgeOffset;
  final bool framed;

  /// 头像取图失败时的续签挂点（见 [PetAvatarRenewal]）；null 保持原行为。
  final PetAvatarRenewal? renewal;

  /// 展示语言（性别徽标的读屏文案）；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  /// 是否在右上角显示更换头像的相机徽标（由外层可点击入口决定）。
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final avatarFallback = Image.asset(
      image,
      fit: BoxFit.cover,
      cacheWidth: (size * 2).round(),
    );
    final inlineBytes = imageBytes;
    final hasInlineImage = inlineBytes != null && inlineBytes.isNotEmpty;
    final avatarImage = ClipRRect(
      borderRadius: BorderRadius.circular(framed ? radius - 3 : radius),
      child: hasInlineImage
          ? Image.memory(
              inlineBytes,
              fit: BoxFit.cover,
              cacheWidth: (size * 2).round(),
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => avatarFallback,
            )
          : PetNetworkImage(
              url: networkImageUrl ?? '',
              fallback: avatarFallback,
              decodeWidth: (size * 2).round(),
              onLoadError: renewal?.onLoadError,
              renewalToken: renewal?.token,
            ),
    );

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: framed
                ? DecoratedBox(
                    // 落影与圆角留在这一层；**性别底色**改由共享的 `PetSexBackdrop`
                    // 画（2026-10-13 第三轮：平涂 → 上浅下深 + 顶端聚光），
                    // 与首页顶栏头像同一份实现（AGENTS §56/§58）。
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x150F172A),
                          offset: Offset(0, 7),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: PetSexBackdrop(
                        sex: sex,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: avatarImage,
                        ),
                      ),
                    ),
                  )
                : avatarImage,
          ),
          if (showEditBadge)
            Positioned(
              top: badgeOffset,
              right: badgeOffset,
              child: const _PetAvatarEditBadge(),
            ),
          if (sex.isKnown)
            Positioned(
              left: badgeOffset,
              bottom: badgeOffset,
              child: PetSexBadge(
                key: sexKey,
                sex: sex,
                size: badgeSize,
                borderWidth: 2,
                language: language,
              ),
            ),
        ],
      ),
    );
  }
}

class _PetAvatarEditBadge extends StatelessWidget {
  const _PetAvatarEditBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: PetAvatarEditBadgeTokens.size,
        height: PetAvatarEditBadgeTokens.size,
        decoration: BoxDecoration(
          color: PetAvatarEditBadgeTokens.fill,
          shape: BoxShape.circle,
          border: Border.all(
            color: PetAvatarEditBadgeTokens.border,
            width: PetAvatarEditBadgeTokens.borderWidth,
          ),
        ),
        child: const Center(
          child: Icon(
            LucideIcons.camera,
            size: PetAvatarEditBadgeTokens.iconSize,
            color: PetAvatarEditBadgeTokens.ink,
          ),
        ),
      ),
    );
  }
}
