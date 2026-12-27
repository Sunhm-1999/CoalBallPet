import 'package:flutter/material.dart';

import '../auth/auth_messages.dart';
import '../theme/pet_tokens.dart';
import 'agreement_prompt_dialog.dart';

/// 登录页「请先同意用户协议和隐私协议」弹窗。
///
/// [onTapDocument] 透传给 [AgreementPromptDialog]：正文里的《用户协议》《隐私协议》
/// 因此可以点开阅读（参数是书名号里的名字）。
class AuthTermsPromptDialog extends StatelessWidget {
  const AuthTermsPromptDialog({
    required this.messages,
    this.onTapDocument,
    super.key,
  });

  final AuthMessageCatalog messages;

  /// 点击正文里 `《…》` 的回调；为空时正文按纯文本渲染。
  final void Function(String name)? onTapDocument;

  @override
  Widget build(BuildContext context) {
    return AgreementPromptDialog(
      dialogKey: const ValueKey('auth-terms-prompt-dialog'),
      title: messages.termsDialogTitle,
      body: messages.termsDialogBody,
      cancelLabel: messages.termsDialogCancel,
      confirmLabel: messages.termsDialogConfirm,
      cancelKey: const ValueKey('auth-terms-prompt-cancel'),
      confirmKey: const ValueKey('auth-terms-prompt-accept'),
      // 用户口径 2026-10-12：登录注册的协议入口不要红色下划线。
      linkUnderline: false,
      // 同一天：「『和』的文案是绿色的，改为灰色」——正文默认是次级灰绿
      // （#5F7568），换成暖灰。
      bodyColor: PetColors.textWarmMuted,
      // 2026-11-25 用户口径（逐字）：「请阅读并同意协议的弹窗，取消和确定的按钮
      // 有点太宽了」——两枚按钮不再各占半卡宽（`Expanded`），改成固定宽度、整体居中
      // （与登录页其它提示弹窗同一条紧凑口径）。
      compactActions: true,
      onTapDocument: onTapDocument,
    );
  }
}
