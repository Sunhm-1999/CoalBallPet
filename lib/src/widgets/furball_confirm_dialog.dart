import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_action_button.dart';

import '../theme/pet_typography.dart';

/// 弹出屏幕居中的通用暖风确认弹窗，提供「取消 / 确认」两个操作。
///
/// 确认后 pop true；取消或点遮罩关闭返回 null/false，调用方按未确认处理。
/// 删除等危险操作传 `danger: true`，图标切换为删除样式并沿用珊瑚主按钮。
///
/// `cancelLabel` / `confirmLabel` 是可选的**覆盖值**：调用方有自己的目录文案
/// （如设备的「删除」）就传进来；不传时由弹窗按当前语言回落
/// `CommonMessageCatalog.cancelLabel` / `confirmLabel`（跨 feature 通用按钮文案，
/// 中文默认输出与改动前逐字一致：取消 / 确认）。
///
/// `icon` 同样是可选覆盖值：不传时沿用 [FurballConfirmDialog] 的默认图标口径
/// （danger 为删除样式，否则帮助样式）；登录注册的账号引导弹窗用它区分
/// 「去注册」与「去登录」两种语义。
///
/// `message` 传 null 时**不渲染正文**（只剩标题与按钮）；`imageAsset` 传了就用
/// 真实物品图顶掉顶部图标（缺图仍回落 [icon]），用于「收起这一件」这类需要
/// 让用户一眼认出处理对象的弹窗。
Future<bool> showFurballConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String? cancelLabel,
  String? confirmLabel,
  bool danger = false,
  IconData? icon,
  String? imageAsset,
  Key? dialogKey,
  Key? cancelKey,
  Key? confirmKey,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x450F172A),
    builder: (dialogContext) => FurballConfirmDialog(
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      danger: danger,
      icon: icon,
      imageAsset: imageAsset,
      dialogKey: dialogKey,
      cancelKey: cancelKey,
      confirmKey: confirmKey,
    ),
  );
  return result ?? false;
}

/// 弹出屏幕居中的**异步**通用确认弹窗：确认后调用 [onConfirm]，在回调完成前
/// 两枚按钮都锁住并展示 loading；回调返回 `true` 才关闭弹窗。
///
/// 与 [showFurballConfirmDialog] 共用同一套视觉（[FurballConfirmDialog]），不新造
/// 样式。用于「确认 → 调写接口 → 成功才关闭」的危险操作（如删除宠物）：接口失败
/// 时弹窗留在原地、按钮恢复可点，调用方可 toast 失败原因让用户重试。
///
/// 遮罩与系统返回在请求在飞时都不关闭弹窗（[PopScope]），避免用户把删除请求
/// 丢在后台又看到一半状态。
Future<bool> showFurballAsyncConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String? cancelLabel,
  String? confirmLabel,
  bool danger = false,
  IconData? icon,
  String? imageAsset,
  Key? dialogKey,
  Key? cancelKey,
  Key? confirmKey,
  required Future<bool> Function() onConfirm,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x450F172A),
    barrierDismissible: false,
    builder: (_) => _FurballAsyncConfirmDialog(
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      danger: danger,
      icon: icon,
      imageAsset: imageAsset,
      dialogKey: dialogKey,
      cancelKey: cancelKey,
      confirmKey: confirmKey,
      onConfirm: onConfirm,
    ),
  );
  return result ?? false;
}

/// [showFurballAsyncConfirmDialog] 的状态壳：只负责锁按钮 / 转圈 / 决定何时 pop。
class _FurballAsyncConfirmDialog extends StatefulWidget {
  const _FurballAsyncConfirmDialog({
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.danger,
    required this.icon,
    required this.imageAsset,
    required this.dialogKey,
    required this.cancelKey,
    required this.confirmKey,
    required this.onConfirm,
  });

  final String title;
  final String? message;
  final String? cancelLabel;
  final String? confirmLabel;
  final bool danger;
  final IconData? icon;
  final String? imageAsset;
  final Key? dialogKey;
  final Key? cancelKey;
  final Key? confirmKey;
  final Future<bool> Function() onConfirm;

  @override
  State<_FurballAsyncConfirmDialog> createState() =>
      _FurballAsyncConfirmDialogState();
}

class _FurballAsyncConfirmDialogState
    extends State<_FurballAsyncConfirmDialog> {
  bool _loading = false;

  Future<void> _handleConfirm() async {
    if (_loading) return;
    setState(() => _loading = true);
    bool succeeded;
    try {
      succeeded = await widget.onConfirm();
    } on Object {
      // 调用方应自己兜住业务错误；这里只保证弹层不会卡死在 loading。
      succeeded = false;
    }
    if (!mounted) return;
    if (succeeded) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_loading,
      child: FurballConfirmDialog(
        title: widget.title,
        message: widget.message,
        cancelLabel: widget.cancelLabel,
        confirmLabel: widget.confirmLabel,
        danger: widget.danger,
        icon: widget.icon,
        imageAsset: widget.imageAsset,
        dialogKey: widget.dialogKey,
        cancelKey: widget.cancelKey,
        confirmKey: widget.confirmKey,
        loading: _loading,
        onConfirm: _handleConfirm,
        onCancel: () => Navigator.of(context).pop(false),
      ),
    );
  }
}

/// 弹出屏幕居中的通用暖风「告知」弹窗：**只有一个主行动**。
///
/// 与 [showFurballConfirmDialog] 共用同一套骨架（图标圆底 + 标题 + 正文 +
/// 胶囊按钮），区别只在没有「取消」这一路：用于「用户先看到结果、再继续下一步」
/// 的流程（如改密码成功 →「密码已修改，请重新登录」→ 回登录页）。按钮点掉
/// （或点遮罩关闭）后 Future 完成，调用方再执行后续导航。
Future<void> showFurballNoticeDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = LucideIcons.circleCheck,
  Key? dialogKey,
  Key? confirmKey,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x450F172A),
    builder: (dialogContext) => FurballConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      icon: icon,
      singleAction: true,
      dialogKey: dialogKey,
      confirmKey: confirmKey,
    ),
  );
}

/// 屏幕居中的通用确认弹窗，视觉沿用毛球余额不足弹窗同族暖风风格。
class FurballConfirmDialog extends StatelessWidget {
  const FurballConfirmDialog({
    super.key,
    required this.title,
    this.message,
    this.cancelLabel,
    this.confirmLabel,
    this.danger = false,
    this.singleAction = false,
    this.loading = false,
    this.onConfirm,
    this.onCancel,
    this.icon,
    this.imageAsset,
    this.dialogKey,
    this.cancelKey,
    this.confirmKey,
  });

  final String title;

  /// 正文；为 null 时不渲染这一段（只剩标题与按钮）。
  final String? message;

  /// 取消按钮文案；为 null 时用 `CommonMessageCatalog.cancelLabel`。
  final String? cancelLabel;

  /// 确认按钮文案；为 null 时用 `CommonMessageCatalog.confirmLabel`。
  final String? confirmLabel;

  final bool danger;

  /// 单行动模式：只渲染主行动（占满一行），不渲染「取消」。
  ///
  /// 与 [showFurballNoticeDialog] 配合用于「告知 + 继续」的弹窗；默认 false 时
  /// 渲染与改动前逐字一致的「取消 / 确认」双列。
  final bool singleAction;

  /// 请求在途：两枚按钮都锁住，主行动展示 [PetDialogActionButton] 的 loading。
  ///
  /// 默认 `false`；静态确认弹窗（`showFurballConfirmDialog`）不传，行为逐字不变。
  /// 异步确认弹窗（[showFurballAsyncConfirmDialog]）在 [onConfirm] 完成前置真。
  final bool loading;

  /// 确认按钮的自定义落点；为 null 时沿用默认 `Navigator.pop(true)`。
  ///
  /// 异步确认弹窗传它来做「先调接口、成功才关」；静态弹窗一个参数都不变。
  final VoidCallback? onConfirm;

  /// 取消按钮的自定义落点；为 null 时沿用默认 `Navigator.pop(false)`。
  final VoidCallback? onCancel;

  /// 图标覆盖值；为 null 时按 [danger] 取删除 / 帮助图标（默认口径不变）。
  final IconData? icon;

  /// 物品图覆盖值（如盆栽素材）：优先于 [icon] 显示，缺图时回落图标口径。
  final String? imageAsset;

  final Key? dialogKey;
  final Key? cancelKey;
  final Key? confirmKey;

  /// 顶部物品图的展示边长（dp）：比 46dp 的图标圆底略大，让盆栽 / 家具的剪影
  /// 在小弹窗里也认得出；不传 [imageAsset] 时完全不占位。
  static const double _imageExtent = 64;

  /// 顶部图标圆底（未给物品图，或物品图缺失时的统一回落）。
  Widget _buildIconBadge() {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFFEF2F2),
        shape: BoxShape.circle,
      ),
      child: ComicIcon(
        icon ?? (danger ? LucideIcons.trash2 : LucideIcons.circleHelp),
        color: danger ? PetColors.danger : PetColors.coral,
        size: 24,
      ),
    );
  }

  /// 顶部物品图：只用 `contain` 保持剪影比例，不加圆底/阴影；图未随包时回落到
  /// 原来的图标圆底，弹窗骨架不塌。
  Widget _buildImage(String asset) {
    return SizedBox(
      width: _imageExtent,
      height: _imageExtent,
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        cacheWidth: 192,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stackTrace) =>
            Center(child: _buildIconBadge()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 通用按钮文案在本组件一处解析：调用方覆盖优先，否则按当前语言取通用目录。
    final common = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(commonMessagesProvider);
    final cancelText = cancelLabel ?? common.cancelLabel;
    final confirmText = confirmLabel ?? common.confirmLabel;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        key: dialogKey,
        // 2026-12-25：HyperOS / Miuix 的弹窗是 32dp squircle 面板，不再落外阴影。
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        decoration: ShapeDecoration(
          color: MiuixTheme.of(context).colors.surfaceVariant,
          shape: const MiuixSquircleBorder(
            cornerRadius: MiuixDialogDefaults.cornerRadius,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (imageAsset != null)
              _buildImage(imageAsset!)
            else
              _buildIconBadge(),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (singleAction)
              SizedBox(
                width: double.infinity,
                child: PetDialogActionButton(
                  key: confirmKey,
                  label: confirmText,
                  primary: true,
                  loading: loading,
                  onTap: loading
                      ? null
                      : (onConfirm ?? () => Navigator.of(context).pop(true)),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: PetDialogActionButton(
                      key: cancelKey,
                      label: cancelText,
                      onTap: loading
                          ? null
                          : (onCancel ??
                                () => Navigator.of(context).pop(false)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PetDialogActionButton(
                      key: confirmKey,
                      label: confirmText,
                      primary: true,
                      loading: loading,
                      onTap: loading
                          ? null
                          : (onConfirm ??
                                () => Navigator.of(context).pop(true)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
