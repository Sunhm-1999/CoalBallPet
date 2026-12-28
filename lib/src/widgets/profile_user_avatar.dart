import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../theme/profile_center_tokens.dart';
import 'pet_network_image.dart';

/// 用户头像：本地自定义头像优先，其次服务端头像，最后回落到煤球宠物默认头像。
class ProfileUserAvatar extends StatelessWidget {
  const ProfileUserAvatar({
    required this.avatarPath,
    required this.avatarUrl,
    required this.size,
    this.showCameraBadge = false,
    this.busy = false,
    super.key,
  });

  final String? avatarPath;
  final String? avatarUrl;
  final double size;
  final bool showCameraBadge;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final fallback = _fallbackAvatar(size);
    final remote = (avatarUrl ?? '').trim();
    final remoteOrFallback = remote.isEmpty
        ? fallback
        : PetNetworkImage(
            url: remote,
            fallback: fallback,
            loadingFallback: fallback,
            keepFallbackUntilFirstFrame: true,
            gaplessPlayback: true,
            decodeWidth: (size * 2).round(),
            fit: BoxFit.cover,
          );

    final localPath = (avatarPath ?? '').trim();
    final image = localPath.isEmpty
        ? remoteOrFallback
        : Image.file(
            File(localPath),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: (size * 2).round(),
            errorBuilder: (_, _, _) => remoteOrFallback,
          );

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Container(
                padding: ProfileCenterStyle.avatarFrameInsets,
                decoration: const BoxDecoration(
                  color: ProfileCenterStyle.avatarFrameColor,
                  shape: BoxShape.circle,
                ),
                child: ClipOval(child: image),
              ),
            ),
            if (busy)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ProfileCenterStyle.avatarLoadingScrim,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: SizedBox.square(
                      dimension: ProfileCenterStyle.avatarLoadingSize,
                      child: CircularProgressIndicator(
                        strokeWidth:
                            ProfileCenterStyle.avatarLoadingStrokeWidth,
                        color: PetColors.onCoral,
                      ),
                    ),
                  ),
                ),
              )
            else if (showCameraBadge)
              const Positioned(
                right: ProfileCenterStyle.avatarBadgeInset,
                bottom: ProfileCenterStyle.avatarBadgeInset,
                child: _AvatarCameraBadge(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackAvatar(double size) {
    final decodeWidth = (size * 3).round();
    return ColoredBox(
      color: ProfileCenterStyle.avatarFallbackFill,
      child: Image.asset(
        ProfileCenterStyle.avatarFallbackAsset,
        fit: BoxFit.cover,
        cacheWidth: decodeWidth,
      ),
    );
  }
}

class _AvatarCameraBadge extends StatelessWidget {
  const _AvatarCameraBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ProfileCenterStyle.avatarBadgeSize,
      height: ProfileCenterStyle.avatarBadgeSize,
      decoration: BoxDecoration(
        color: ProfileCenterStyle.avatarBadgeFill,
        shape: BoxShape.circle,
        border: Border.all(
          color: PetColors.surface,
          width: ProfileCenterStyle.avatarBadgeBorderWidth,
        ),
      ),
      child: const Icon(
        LucideIcons.camera,
        size: ProfileCenterStyle.avatarBadgeIconSize,
        color: ProfileCenterStyle.avatarBadgeInk,
      ),
    );
  }
}
