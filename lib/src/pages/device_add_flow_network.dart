import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_sticker_icon.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddNetworkChoicePanel extends StatelessWidget {
  const DeviceAddNetworkChoicePanel({
    required this.onWifi,
    required this.on4g,
    super.key,
  });

  final VoidCallback onWifi;
  final VoidCallback on4g;

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const ValueKey('device-add-network-choice'),
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 42,
          height: 118,
          child: Center(child: MaoqiuButlerOrb(size: 96)),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 176,
          child: Text(
            '需要先重置设备，然后选择设备网络类型',
            textAlign: TextAlign.center,
            textScaler: deviceAddTextScaler,
            style: TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.cardTitle,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 222.390625,
          child: Column(
            children: [
              DeviceAddNetworkCard(
                key: const ValueKey('device-add-network-wifi'),
                kind: 'wifi',
                title: 'Wi-Fi 设备',
                subtitle: '配置家庭 Wi-Fi 后展示二维码',
                onTap: onWifi,
              ),
              const SizedBox(height: 13),
              DeviceAddNetworkCard(
                key: const ValueKey('device-add-network-4g'),
                kind: '4g',
                title: '4G 设备',
                subtitle: '无需配置网络，直接展示二维码',
                onTap: on4g,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class DeviceAddNetworkCard extends StatelessWidget {
  const DeviceAddNetworkCard({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final String kind;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wifi = kind == 'wifi';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // 2026-10-28 用户口径（逐字）：「两个按钮的高度太高了」——WiFi / 4G 这两枚
      // 选项卡片 78 → **66**，内边距 12 → 10；图标 34 与两行文字仍在卡内居中。
      //
      // 2026-11-20：两行文字（16×1.5 = 24 + 2 + 13×1.5 = 19.5 ≈ 45.5）正好顶到
      // 「66 − 上下各 10」的 46dp 内容高，字体度量取整后会溢出 1dp，卡片角上出现
      // 黄黑斜纹（overflow 提示）。垂直内边距收到 8dp，内容区回到 50dp。
      child: Container(
        height: 66,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFFFE),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              offset: Offset(0, 8),
              blurRadius: 18,
            ),
          ],
        ),
        child: Row(
          children: [
            // 2026-10-27 用户口径（附 `icon-wifi.png` / `icon-4g.png`）：「设备扫手机添加
            // 里面的 wifi 设备和 4g 设备的图标换一下」——原来那枚 52dp 色块里用
            // `CustomPaint` 画的信号图形下线，改成 40dp 成品贴纸（自带底色与立体感），
            // 卡片高度 78、文字列与右侧箭头都不动。
            // 2026-10-28 两轮：先「图标小一些」40 → 34，同日「统一添加设备流程里面的
            // 图片图标」再收到全 App 那一档 **36**。
            SizedBox.square(
              dimension: 36,
              child: PetStickerIcon(
                wifi ? PetAssets.deviceAddWifiIcon : PetAssets.deviceAdd4gIcon,
                size: 36,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(
              width: 20,
              height: 20,
              child: Center(
                child: SizedBox(
                  width: 6,
                  height: 10,
                  child: CustomPaint(painter: DeviceAddForwardPainter()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
