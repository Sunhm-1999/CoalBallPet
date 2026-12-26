import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 直播分享底部弹层：展示分享链接，支持复制。
///
/// 分享内容只含设备身份，不携带房主会话凭据；观众用自己的账号打开链接后
/// 由 App 以 `Mode="relay"` 独立起会话观看。
final class CameraLiveShareSheet extends StatefulWidget {
  const CameraLiveShareSheet({
    required this.link,
    this.notice,
    this.messages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  final String link;

  /// 可选的提示文案（如 relay 回退 p2p 后的说明）。
  final String? notice;

  final DeviceMessageCatalog messages;

  @override
  State<CameraLiveShareSheet> createState() => _CameraLiveShareSheetState();
}

final class _CameraLiveShareSheetState extends State<CameraLiveShareSheet> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.link));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      child: SafeArea(
        top: false,
        // 2026-11-17 吸底适配复核：底部安全区由这层 `SafeArea` 让出，内距只留
        // 18；改前这里再加一次 `padding.bottom`，按钮被顶高一整格安全区。
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            key: const ValueKey('camera-share-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.messages.shareLiveTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.text,
                  // 底部弹窗居中标题统一档（用户口径 2026-10-30）。
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.messages.shareLiveHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.textTertiary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                ),
              ),
              if (widget.notice case final notice?) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    notice,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFB05F2E),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F1EC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  widget.link,
                  style: const TextStyle(
                    color: Color(0xFF6F5E55),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 46,
                // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
                // 2026-10-15）：几何沿用原值（铺满弹层内容宽、46dp 可见高、15dp 白字
                // w700），圆角并入规范的 [PetRadius.control]；原来那颗 M3
                // `FilledButton` 没有按压缩放，故 `feedback: none`。
                child: PetPrimaryActionButton(
                  key: const ValueKey('camera-share-copy'),
                  label: _copied
                      ? widget.messages.shareLinkCopied
                      : widget.messages.shareCopyLabel,
                  onTap: _copy,
                  height: 46,
                  fontSize: PetTextSize.cardTitle,
                  fontWeight: PetTextWeight.bold,
                  feedback: PetPressFeedback.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
