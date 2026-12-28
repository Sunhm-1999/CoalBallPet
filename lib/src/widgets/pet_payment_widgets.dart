import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../payments/payment_models.dart';
import '../theme/pet_tokens.dart';
import 'pet_pressable.dart';
import 'profile_painters.dart';

import '../theme/pet_typography.dart';

/// 支付方式选择（微信 / 支付宝）：白卡 + 分隔线 + 右侧选中圆。
///
/// 2026-11-04 从「护理收银台」的私有 `_PayMethods` 抽出来：商户新链路的收银台
/// 是第二处调用，按 AGENTS §56–§60 收敛成这一份，视觉与几何逐项保持原样。
///
/// [options] 由调用方给（顺序即展示顺序，文案也由各页的文案目录提供），
/// 选中值是 [PaymentChannel]，不绑定某条业务链路的枚举。
class PetPayMethodPicker extends StatelessWidget {
  const PetPayMethodPicker({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<PetPayMethodOption> options;
  final PaymentChannel selected;
  final ValueChanged<PaymentChannel> onSelected;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.control),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.control),
          border: Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Column(
          children: <Widget>[
            for (var index = 0; index < options.length; index++) ...[
              if (index > 0)
                const Divider(height: 1, color: PetColors.taskSkinBorder),
              _MethodRow(
                label: options[index].label,
                channel: options[index].channel,
                selected: selected == options[index].channel,
                onTap: () => onSelected(options[index].channel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 一个可选的支付渠道 + 名称（`微信支付` / `支付宝`）。
final class PetPayMethodOption {
  const PetPayMethodOption({required this.channel, required this.label});

  final PaymentChannel channel;
  final String label;
}

/// 支付方式行：**真实渠道标识** + 名称 + 右侧选中圆。
///
/// 渠道标识走「面性」品牌图标（用户口径 2026-10-28：「这个图标，不对……微信和支付宝的
/// 图标，这里都用面性的」）：见 [_PayMethodBadge]。原来那两枚「微 / 支」汉字图标不再
/// 使用——汉字既会被误读成文案，也和底栏支付按钮上的渠道标识对不上。
class _MethodRow extends StatelessWidget {
  const _MethodRow({
    required this.label,
    required this.channel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final PaymentChannel channel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.control,
      onTap: onTap,
      child: DecoratedBox(
        // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
        // 右侧原有单选圆保留，行内文字不变。
        decoration: BoxDecoration(
          color: selected ? PetListSelectStyle.face : Colors.transparent,
          border: selected ? PetListSelectStyle.border : null,
          borderRadius: BorderRadius.circular(PetRadius.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.all(PetSpacing.s3),
          child: Row(
            children: <Widget>[
              _PayMethodBadge(channel: channel),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Text(
                  label,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.micro,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: selected ? PetColors.coral : PetColors.onCoral,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? PetColors.coral
                        : PetColors.taskSkinBorder,
                  ),
                ),
                child: selected
                    ? const Icon(
                        LucideIcons.check,
                        size: PetIconSize.inline,
                        color: PetColors.onCoral,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 渠道图标：iconfont 的「面性」徽标（28dp，整枚图标自带品牌色圆角方块）。
///
/// 支付宝那枚是需求方提供的原图（1024 网格整条路径，[AlipayBadgePainter]），微信用
/// 官方双气泡字形（[WechatBadgePainter]，眼孔按方块色挖）。两枚都把「方块 + 字标」
/// 画在同一个画布里，所以这里不再垫底板、也不再套圆角容器。
class _PayMethodBadge extends StatelessWidget {
  const _PayMethodBadge({required this.channel});

  final PaymentChannel channel;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 28,
      child: CustomPaint(
        painter: channel == PaymentChannel.wechat
            ? const WechatBadgePainter()
            : const AlipayBadgePainter(),
      ),
    );
  }
}

/// 收银台摘要行：左灰标签 + 右深色值（同一行、值右对齐）。
///
/// 2026-11-04 与 [PetPayMethodPicker] 同批从护理收银台抽出：商户收银台 / 订单详情
/// 的金额明细是第二、第三处，按 AGENTS §56–§60 收敛；字号、行高、左右间距均按
/// 护理收银台原值。
class PetPayLine extends StatelessWidget {
  const PetPayLine({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          label,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.medium,
          ),
        ),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }
}
