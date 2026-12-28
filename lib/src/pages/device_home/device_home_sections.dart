import 'package:flutter/material.dart';

import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';

/// 设备主页功能格的一项：图标 + 文案 + 跳转。
final class DeviceHomeAction {
  const DeviceHomeAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// 「常用功能」小标题。
class DeviceHomeSectionLabel extends StatelessWidget {
  const DeviceHomeSectionLabel({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: PetTextSize.caption,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: PetColors.text,
        ),
      ),
    );
  }
}

/// 3–5 列功能盘：白底发丝线圆角块 + 近黑线性图标，不按功能换色。
class DeviceHomeFunctionGrid extends StatelessWidget {
  const DeviceHomeFunctionGrid({super.key, required this.actions});

  final List<DeviceHomeAction> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // 2–5 项排成完整的一行；6 项（含独立解绑项）排成 3×2，避免 5+1。
          final int columns = actions.length <= 5
              ? actions.length.clamp(2, 5)
              : 3;
          final double itemWidth = constraints.maxWidth / columns;
          return Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 10,
            children: <Widget>[
              for (final DeviceHomeAction action in actions)
                SizedBox(
                  width: itemWidth,
                  child: _FunctionCell(action: action),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FunctionCell extends StatelessWidget {
  const _FunctionCell({required this.action});

  final DeviceHomeAction action;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      onTap: action.onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: action.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PetColors.surfaceBorder),
                ),
                child: Icon(
                  action.icon,
                  size: PetIconSize.small,
                  color: PetColors.text,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: PetTextSize.micro,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: PetColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
