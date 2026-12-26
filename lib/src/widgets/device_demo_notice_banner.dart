import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 模拟体验提示条：告知用户当前为模拟界面、数据仅供演示。
///
/// 与 `PetType.fixedTextScaler` 不同，这里沿用模拟体验族既有的
/// `TextScaler.noScaling` 与配色 token，供运动健康模拟页、设备虚拟体验
/// 详情页等所有「未接入设备 → 假装体验」页面共用一份实现。
class DeviceDemoNoticeBanner extends StatelessWidget {
  const DeviceDemoNoticeBanner({
    this.message,
    this.language = AppLanguage.chinese,
    super.key,
  });

  /// 提示文案；不传时按 [language] 取目录里的默认一句。
  final String? message;

  /// 默认文案的语言；缺省中文，由调用方传当前语言。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final text =
        message ?? FirstUseMessageCatalog(language).deviceDemoNoticeBanner;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x59C56E49)),
      ),
      child: Row(
        children: [
          const ComicIcon(LucideIcons.info, size: 16, color: Color(0xFF1978E4)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xFF1978E4),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
