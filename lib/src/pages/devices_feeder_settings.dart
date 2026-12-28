// 喂食器设置、名称行与操作按钮。

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import 'devices_common.dart';
import 'devices_feeder_controls.dart';

import '../theme/pet_typography.dart';

class FeederSettingsActions extends StatelessWidget {
  const FeederSettingsActions({
    super.key,
    required this.onUnbind,
    this.leave = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final VoidCallback onUnbind;
  final bool leave;

  /// 设备词表；缺省中文目录，不传时输出与改造前逐字一致。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return FeederDangerButton(
      label: leave ? messages.leaveShareAction : messages.unbindDeviceAction,
      onTap: onUnbind,
    );
  }
}

class FeederSettingsRow extends StatelessWidget {
  const FeederSettingsRow({
    super.key,
    required this.title,
    required this.detail,
    required this.trailing,
    this.onTap,
    this.semanticLabel,
    this.last = false,
  });

  final String title;
  final String detail;
  final Widget trailing;

  /// 整行点击回调（整块区域都可点，而不是只认 [trailing] 里的那个图标）。
  ///
  /// 为 null 时整行不可点，输出与改造前逐像素一致；开关 / 按钮行传 null 即可。
  final VoidCallback? onTap;

  /// 整行可点时的无障碍标签；缺省用 [title]。
  final String? semanticLabel;

  final bool last;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                // 2026-11-19 用户口径（逐字）：「删除出粮语音设置项下面的未设置」——
                // detail 为空串时整行小字（含 4dp 间距）都不渲染，行里只留标题与
                // trailing；其它调用点传的都是非空文案，行为不变。
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: PetTextSize.micro,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return row;
    // 整行（含左右留白与右侧箭头）都是热区；按压色留空，视觉与不可点行一致
    // （用户口径 2026-11-17：「出粮语音这一整块点击都有效」，原来只有 > 能点）。
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: semanticLabel ?? title,
      child: row,
    );
  }
}
