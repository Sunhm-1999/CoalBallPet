import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_action_button.dart';
import 'pet_pressable.dart';

/// 「密码已修改」告知弹窗：整枚弹窗用猫狗探头 + 白色装饰牌的底图。
///
/// 2026-11-19 用户口径（逐字）：「密码已修改的弹窗改为用这个呀，然后标题文案和按钮位置
/// 要合适」——原来走通用 [showFurballNoticeDialog]（图标圆底 + 白卡），现在改用装饰牌
/// 素材：猫狗探头占上半幅、白色圆角牌在下方，标题落在白牌上半、正文居中、主按钮贴白牌
/// 下沿，所有文字都压在白牌空白区里，不压到猫狗探头那一段。
Future<void> showPasswordChangedDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  Key? dialogKey,
  Key? confirmKey,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x450F172A),
    builder: (dialogContext) => _PasswordChangedDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      dialogKey: dialogKey,
      confirmKey: confirmKey,
    ),
  );
}

class _PasswordChangedDialog extends StatelessWidget {
  const _PasswordChangedDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.dialogKey,
    this.confirmKey,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Key? dialogKey;
  final Key? confirmKey;

  /// 素材：原图 1254² 缩到 900²（展示 300dp × 3x）、透明底。
  /// 猫狗探头在上、白色圆角牌在下。
  static const String _asset = 'assets/pet_app/password-changed-notice.png';

  /// 弹窗边长（dp）：素材是 1:1，整枚弹窗严格等比。
  static const double _extent = 300;

  /// 白色圆角牌在素材里的相对位置（按 900² 实测：左 ~8.8% / 右 ~91.3% /
  /// 上 ~33.5% / 下 ~92.5%）。
  static const double _cardTop = 0.335;
  static const double _cardBottom = 0.925;
  static const double _cardLeft = 0.088;
  static const double _cardRight = 0.913;

  @override
  Widget build(BuildContext context) {
    const cardTop = _extent * _cardTop;
    const cardBottom = _extent * _cardBottom;
    const cardLeft = _extent * _cardLeft;
    const cardRight = _extent * _cardRight;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 34),
      child: SizedBox.square(
        dimension: _extent,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                _asset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                cacheWidth: 900,
                excludeFromSemantics: true,
              ),
            ),
            // 内容只落在白牌里：左右各比白牌内收 16dp，上边留 12dp，下边留 12dp。
            Positioned(
              left: cardLeft + 16,
              right: _extent - cardRight + 16,
              top: cardTop + 12,
              height: cardBottom - cardTop - 24,
              child: Column(
                key: dialogKey,
                children: [
                  // 2026-11-19 用户口径（逐字）：「标题稍微往下移动一些」——白牌上沿到
                  // 标题之间多留 8dp，标题整体下移；按钮仍贴白牌下沿，位置不动。
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Center(
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          // 2026-11-19 用户口径（逐字）：「下面的小文案不要是绿色的，
                          // 要是灰色的」——`textSecondary`（#5F7568）是薄荷灰，落在白牌
                          // 上读作绿色；换成插画白卡专用的暖灰 [PetColors.warmMutedInk]，
                          // 与「确认申请注销」等弹窗的说明文案同一档。
                          color: PetColors.warmMutedInk,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.body,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: PetPrimaryActionButton(
                      key: confirmKey,
                      label: confirmLabel,
                      onTap: () => Navigator.of(context).pop(),
                      height: 44,
                      fontSize: PetTextSize.button,
                      feedback: PetPressFeedback.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
