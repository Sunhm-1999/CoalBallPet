import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/pet_archive_calendar_tokens.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../care_archive_messages.dart';

/// 本地记录照片：路径缺失 / 文件不存在 / 解码失败都显示同一块占位，不留破图。
class CarePhotoView extends StatelessWidget {
  const CarePhotoView({
    required this.path,
    required this.messages,
    this.height = PetArchiveCalendarStyle.photoPreviewHeight,
    super.key,
  });

  final String? path;
  final PetArchiveCalendarMessages messages;
  final double height;

  @override
  Widget build(BuildContext context) {
    final target = path?.trim() ?? '';
    if (target.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetArchiveCalendarStyle.cardRadius),
      child: Container(
        height: height,
        width: double.infinity,
        color: PetColors.surfaceMuted,
        child: Image.file(
          File(target),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (context, error, stackTrace) =>
              _PhotoFallback(messages: messages),
        ),
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({required this.messages});

  final PetArchiveCalendarMessages messages;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.imageOff,
            size: PetArchiveCalendarStyle.iconLarge,
            color: PetColors.textTertiary,
          ),
          const SizedBox(height: PetArchiveCalendarStyle.tightGap),
          Text(messages.photoLoadFailed, style: PetTypography.caption),
        ],
      ),
    );
  }
}
