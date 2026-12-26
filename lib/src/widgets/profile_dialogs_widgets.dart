import 'package:flutter/material.dart';

import '../auth/auth_messages.dart';
import '../auth/auth_repository.dart';
import '../data/content_safety.dart';
import '../network/api_transport_types.dart';
import '../profile/profile_messages.dart';
import 'pet_action_button.dart';
import 'pet_flat_button.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class NicknameDialog extends StatefulWidget {
  const NicknameDialog({
    required this.initialName,
    required this.repository,
    required this.messages,
    required this.profileMessages,
    required this.onSessionFailure,
    super.key,
  });

  final String initialName;
  final AuthRepository repository;
  final AuthMessageCatalog messages;

  /// 「我的」页文案目录（弹层标题、输入提示与按钮文字）。
  final ProfileMessageCatalog profileMessages;

  final ValueChanged<AuthFailure> onSessionFailure;

  @override
  State<NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<NicknameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  RequestCancellation? _cancellation;
  String? _error;
  bool _submitting = false;

  Future<void> _save() async {
    final next = _controller.text.trim();
    if (next.isEmpty || next.runes.length > 12) {
      setState(() {
        _error = widget.messages
            .present(
              const AuthFailure(kind: AuthFailureKind.invalidProfileField),
            )
            .message;
      });
      return;
    }
    // 昵称是公开展示的 UGC：命中内容安全词库就地提示并留在弹层，**不下发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`），
    // 服务端 `user_rpc` 会用同一套词表独立判定，客户端预检只是即时反馈。
    if (shortNameContainsSensitive(next)) {
      setState(() => _error = widget.profileMessages.nicknameSensitive);
      return;
    }
    final cancellation = RequestCancellation();
    _cancellation = cancellation;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await widget.repository.updateDisplayName(
      next,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_cancellation, cancellation)) return;
    _cancellation = null;
    switch (result) {
      case UserProfileSucceeded(:final profile):
        Navigator.pop(context, profile);
        return;
      case UserProfileFailed(:final failure):
        if (failure.kind == AuthFailureKind.unauthenticated ||
            failure.kind == AuthFailureKind.refreshTokenInvalid) {
          Navigator.of(context).removeRoute(ModalRoute.of(context)!);
          widget.onSessionFailure(failure);
          return;
        }
        // 服务端兜底：昵称命中内容安全词表（`USER_NICKNAME_SENSITIVE`）时用与本地预检
        // 同一句提示；正常路径本地已经拦住，这一条只在旧包 / 词库未覆盖时出现。
        final message = failure.serverCode == 'USER_NICKNAME_SENSITIVE'
            ? widget.profileMessages.nicknameSensitive
            : widget.messages.present(failure).message;
        // 取消（会话已结束/请求已作废）没有用户可见文案：直接关掉提交弹层，
        // 不能把空字符串当成错误提示留在弹层里。
        if (message.isEmpty) {
          Navigator.of(context).removeRoute(ModalRoute.of(context)!);
          return;
        }
        setState(() {
          _submitting = false;
          _error = message;
        });
        return;
    }
  }

  @override
  void dispose() {
    _cancellation?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _error == null
        ? const Color(0xFFE5E7EB)
        : const Color(0xFFE66F63);
    return PopScope(
      canPop: !_submitting,
      // 弹窗位置**固定**：键盘弹出 / 收起时它一动不动（用户口径 2026-10-14：「点击修改
      // 昵称时，弹窗不应该被键盘顶上去，而是应该直接显示弹窗在固定位置」）。
      //
      // 做法是把这层子树里的 `viewInsets` 抹掉：`Dialog` 自己会拿
      // `MediaQuery.viewInsetsOf(context).bottom` 当底部内衬（`AnimatedPadding`），
      // 键盘一弹起就把整块往上推。这里让 `Dialog` 读到的键盘占位是 0，它按普通的居中
      // 摆放，打开就是最终位置、之后不再移动。只去 `viewInsets`、**保留安全区
      // `padding`**（刘海 / home indicator 的避让照旧）。
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: Dialog(
          key: const ValueKey('profile-nickname-dialog'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          // 位置：改成**顶对齐**（用户口径 2026-10-14 追加：「弹窗往上面一些，离键盘太近」）。
          //
          // 原来靠 `insetPadding` 的上下对称 24 让 `Dialog` **居中**：在华为 WLZ-AN00
          // 上弹窗底边（约 480）正好落在输入法上沿（约 470）附近，看着快贴到键盘、还被压住
          // 几个 dp。现在顶对齐到距屏幕顶 160（含状态栏，与安全区无关，所以任何机型都
          // 不会跑偏），弹窗底边落在约 350，与键盘之间留出上百 dp；键盘显隐时它**依旧
          // 一动不动**（上一轮「位置固定」的口径不变，仍由外层 `removeViewInsets` 保证）。
          alignment: Alignment.topCenter,
          insetPadding: const EdgeInsets.fromLTRB(20, 160, 20, 24),
          child: Container(
            width: 318,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              // 2026-11-19 用户口径（逐字）：「修改昵称的弹窗好像不是纯白」——
              // 底色从近白的暖青 `#F7FCFA` 换成**纯白**。
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xD1FFFFFF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x38452E25),
                  blurRadius: 44,
                  offset: Offset(0, 20),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.profileMessages.editNicknameTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                    color: PetColors.text,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: PetColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                    boxShadow: _error == null
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x1AE66F63),
                              spreadRadius: 3,
                            ),
                          ],
                  ),
                  child: TextField(
                    key: const ValueKey('profile-nickname-input'),
                    controller: _controller,
                    autofocus: true,
                    maxLength: 12,
                    maxLines: 1,
                    cursorColor: const Color(0xFF111827),
                    style: const TextStyle(
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.body,
                      color: PetColors.text,
                    ),
                    decoration: InputDecoration(
                      hintText: widget.profileMessages.newNicknameHint,
                      hintStyle: const TextStyle(
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        color: Color(0xFF757575),
                      ),
                      counterText: '',
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 2, right: 2, top: 7),
                    child: Text(
                      _error!,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                        color: Color(0xFFD45C41),
                      ),
                    ),
                  ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: NicknameActionButton(
                        label: widget.profileMessages.cancelLabel,
                        // 2026-11-19 用户口径（逐字）：「取消按钮好像不对，参考其他取消
                        // 按钮的样式」——从暖中性实底的 `soft` 档换成与全 App 弹窗
                        // 取消按钮同一档的 `secondary`（白底 + 发丝描边 + 深墨字），
                        // 45 高 / 圆角 14 / 字号 13 的几何不动。
                        tone: PetFlatButtonTone.secondary,
                        onPressed: _submitting
                            ? null
                            : () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
                      // 用户口径 2026-10-15「所有这样的按钮都按新按钮规范做」）：几何沿用
                      // 原值（可见高 45、字 13 / w800、铺满左列），圆角并入规范的
                      // PetRadius.control(16)；key / 文案 / 回调一行未动。
                      // 提交中原来就是不可点（旧实现把珊瑚底降到 60% 透明度），换成共享
                      // 按钮的禁用口径（米白平底 + 次要字色，见 §38）。
                      // 原实现是 `Material + InkWell`，没有按压缩放，反馈沿用
                      // [PetPressFeedback.none]。
                      child: PetPrimaryActionButton(
                        key: const ValueKey('profile-nickname-save'),
                        label: widget.profileMessages.saveLabel,
                        onTap: _submitting ? null : _save,
                        height: 45,
                        feedback: PetPressFeedback.none,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 弹层里的**弱行动**按钮（「取消」）：扁平口径的 `soft` 档（暖中性实底 + 次级墨字，
/// 无描边、无落影），与右侧珊瑚主行动配成一对（用户口径 2026-12）。
///
/// 材质与禁用态都交给共享的 [PetFlatButton]：提交中（[onPressed] 为 null）退回扁平
/// 禁用档，不再用「同色 60% 透明」的压淡写法。几何（45 高 / 圆角 14 / 字号 13 / w800）
/// 与语义、回调逐项沿用改造前的取值；原实现是 `Material + InkWell`（没有按压缩放），
/// 反馈沿用 [PetPressFeedback.none]。
class NicknameActionButton extends StatelessWidget {
  const NicknameActionButton({
    required this.label,
    this.onPressed,
    this.tone = PetFlatButtonTone.soft,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  /// 档位；默认 `soft`（见类注释），需要危险 / 次行动时由调用方显式给。
  final PetFlatButtonTone tone;

  @override
  Widget build(BuildContext context) {
    return PetFlatButton(
      label: label,
      onTap: onPressed,
      tone: tone,
      height: 45,
      radius: 14,
      fontSize: PetTextSize.label,
      feedback: PetPressFeedback.none,
    );
  }
}
