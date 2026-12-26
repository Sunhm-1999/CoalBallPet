import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';

import '../theme/pet_typography.dart';

/// 「确认退出设备添加」弹窗的**整卡插画版式**。
///
/// 2026-10-27 用户口径（附「哭泣萌宠探头白色告示牌_透明.png」）：「确认退出设备添加的
/// 提示弹窗卡片换一下，然后文案和按钮要适配白色卡片显示合适的位置和大小」；随后又指出
/// 「按钮位置不对，你看看其他类似弹窗怎么做的」——所以这里不再自己估坐标，而是照抄
/// 工程里**同类插画弹窗**（`widgets/illustration_confirm_dialog.dart` 的
/// `PetIllustrationConfirmDialog`，退出登录 / 申请注销共用）那一套几何：
///
/// * 弹窗基准宽 320（窄屏取 `屏幕宽 - 48`），插画 1:1 铺满；
/// * 内容区 = 白色牌面内缩「牌面宽度 × 8%」，上下再留牌面高度的 20% / 13%；
/// * 标题 18 号 w900、与说明间距 12、说明居中，**按钮用 `Spacer` 推到牌面底部**，
///   两枚等宽（间距 8）、高度 42，样式走共享的 [PetDialogActionButton]。
///
/// 牌面矩形（本图 1254×1254 实测，白像素占比法）：x `0.0766..0.9226` /
/// y `0.355..0.953`。上面的比例常量与 `PetIllustrationConfirmDialog` 保持一致，
/// 改一边请同步另一边。
class DeviceExitBoardDialog extends StatelessWidget {
  const DeviceExitBoardDialog({
    required this.title,
    required this.hint,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.cancelKey,
    this.confirmKey,
    super.key,
  });

  /// 弹窗标题（`确认退出设备添加？`）。
  final String title;

  /// 标题下面那句说明。
  final String hint;

  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// 两枚按钮的 key（两个入口各一套，出图 / 用例按各自 key 定位）。
  final Key? cancelKey;
  final Key? confirmKey;

  /// 白色告示牌的牌面矩形（相对整图比例：左 / 右 / 上 / 下）。
  static const ({double left, double right, double top, double bottom})
  _cardRect = (left: 0.0766, right: 0.9226, top: 0.355, bottom: 0.953);

  static const double _baseWidth = 320;
  static const double _actionHeight = 42;

  /// 与 `PetIllustrationConfirmDialog` 同一组内缩 / 留白比例。
  static const double _cardInsetRatio = 0.08;
  static const double _plateTopPaddingRatio = 0.20;
  static const double _plateBottomPaddingRatio = 0.13;

  @override
  Widget build(BuildContext context) {
    final width = math.min(_baseWidth, MediaQuery.sizeOf(context).width - 48);
    final height = width;
    final cardWidth = width * (_cardRect.right - _cardRect.left);
    final inset = cardWidth * _cardInsetRatio;
    final plateHeight = height * (_cardRect.bottom - _cardRect.top);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          // 插画自带圆角与柔和落影，不再套一层白卡。
          Positioned.fill(
            child: Image.asset(
              PetAssets.deviceAddExitBoard,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            left: width * _cardRect.left + inset,
            right: width * (1 - _cardRect.right) + inset,
            top: height * _cardRect.top + plateHeight * _plateTopPaddingRatio,
            bottom:
                height * (1 - _cardRect.bottom) +
                plateHeight * _plateBottomPaddingRatio,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  hint,
                  textAlign: TextAlign.center,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
                const Spacer(),
                // 两枚按钮等宽、整组居中；样式与其它插画弹窗同一颗共享按钮。
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PetDialogActionButton(
                        key: cancelKey,
                        label: cancelLabel,
                        height: _actionHeight,
                        // 2026-11-11 用户口径（逐字）：「为啥确认退出设备添加的继续添加
                        // 按钮文案是绿色的，应该是黑色的呀」——次行动默认字色是灰绿
                        // [PetColors.textSecondary]（0xFF4B5563），这颗按钮改用暖墨色
                        // [PetColors.text]（与登录引导弹窗的取消按钮同一档）。
                        inkColor: PetColors.text,
                        // 2026-11-11 用户口径（逐字）：「继续添加的按钮描边也应该是
                        // 灰色的呀」——共享描边偏绿，这颗按钮改用中性灰。
                        borderColor: PetFlatButtons.dialogSecondaryBorder,
                        onTap: onCancel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PetDialogActionButton(
                        key: confirmKey,
                        label: confirmLabel,
                        height: _actionHeight,
                        primary: true,
                        onTap: onConfirm,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
