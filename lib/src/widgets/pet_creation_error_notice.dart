import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';

/// 添加宠物流程里的表单 / 创建错误条。
///
/// 版式来自原建档页的 `_PetProfileError`（2026-11-23 的浅珊瑚提示条）；现在档案页
/// 校验与庆祝页创建失败共用同一份，避免两处各写一条。
class PetCreationErrorNotice extends StatelessWidget {
  const PetCreationErrorNotice({
    required this.message,
    this.textAlign = TextAlign.start,
    super.key,
  });

  final String message;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F1),
        border: Border.all(color: const Color(0xFFF3B2AA)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        textAlign: textAlign,
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: Color(0xFFC8544B),
          fontSize: PetTextSize.caption,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}
