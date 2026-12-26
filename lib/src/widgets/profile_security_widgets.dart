import '../theme/pet_tokens.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/auth_messages.dart';
import '../auth/auth_models.dart';
import '../auth/auth_repository.dart';
import '../network/api_transport_types.dart';
import '../profile/profile_messages.dart';
import 'password_changed_dialog.dart';
import '../pages/auth_page_fields.dart';
import 'pet_action_button.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

InputDecoration profileFieldDecoration({String? hint, String? error}) {
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    borderSide: BorderSide(color: Color(0xFFE5E7EB)),
  );
  return InputDecoration(
    hintText: hint,
    // 2026-11-19 用户口径（逐字）：「联系方式的输入框里面的文案太多了，然后太粗了，
    // 提交反馈里面的也是，文案太粗了」——hint 不再吃主题的偏粗字重：
    // 统一 15dp / w400 / 行高 1.0、暖灰 `0xFF4B5563`（与注册页 hint 同档）。
    hintStyle: const TextStyle(
      color: Color(0xFF4B5563),
      fontSize: 15,
      height: 1.0,
      fontWeight: FontWeight.w400,
      fontFamily: PetFonts.sans,
    ),
    errorText: error,
    counterText: '',
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: border,
    enabledBorder: border,
    focusedBorder: border,
    errorBorder: border.copyWith(
      borderSide: const BorderSide(color: Color(0xFFD75B50)),
    ),
    focusedErrorBorder: border.copyWith(
      borderSide: const BorderSide(color: Color(0xFFD75B50)),
    ),
  );
}

class PasswordResetCard extends StatefulWidget {
  const PasswordResetCard({
    required this.maskedPhone,
    required this.repository,
    required this.messages,
    required this.profileMessages,
    required this.onNotice,
    required this.onFailure,
    required this.onSaved,
    super.key,
  });

  final String maskedPhone;
  final AuthRepository repository;
  final AuthMessageCatalog messages;

  /// 「我的」页文案目录（重置密码卡片与进度条）。
  final ProfileMessageCatalog profileMessages;

  final ValueChanged<String> onNotice;
  final ValueChanged<AuthFailure> onFailure;
  final VoidCallback onSaved;

  @override
  PasswordResetCardState createState() => PasswordResetCardState();
}

class PasswordResetCardState extends State<PasswordResetCard> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _verified = false;
  bool _sendingCode = false;
  bool _submitting = false;
  bool _succeeded = false;

  /// 第二步两个密码框的明文 / 密文状态（与注册页同一套眼睛按钮口径）。
  bool _passwordVisible = false;
  bool _confirmationVisible = false;
  int? _resendSeconds;
  DateTime? _resendDeadline;
  Timer? _resendTimer;
  RequestCancellation? _codeCancellation;
  RequestCancellation? _resetCancellation;
  String? _error;

  bool returnToVerification() {
    if (!_verified) return false;
    if (_submitting || _succeeded) return true;
    setState(() {
      _verified = false;
      _error = null;
    });
    return true;
  }

  Future<void> _sendCode() async {
    if (_sendingCode || _resendSeconds != null) return;
    _codeCancellation?.cancel();
    final cancellation = RequestCancellation();
    _codeCancellation = cancellation;
    setState(() {
      _sendingCode = true;
      _error = null;
    });
    final result = await widget.repository.sendCurrentPasswordVerificationCode(
      cancellation: cancellation,
    );
    if (!mounted || !identical(_codeCancellation, cancellation)) return;
    _codeCancellation = null;
    switch (result) {
      case AuthActionSucceeded():
        _startResendCountdown();
        return;
      case AuthActionFailed(:final failure):
        setState(() => _sendingCode = false);
        widget.onFailure(failure);
        return;
    }
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    _resendDeadline = DateTime.now().add(const Duration(seconds: 60));
    setState(() {
      _sendingCode = false;
      _resendSeconds = 60;
    });
    widget.onNotice(widget.messages.accountCodeAccepted);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final deadline = _resendDeadline;
      final remaining = deadline == null
          ? 0
          : (deadline.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _resendDeadline = null;
          _resendSeconds = null;
        });
      } else {
        setState(() => _resendSeconds = remaining);
      }
    });
  }

  /// 第一步「下一步」：验证码没填 / 不是 6 位时弹 toast，按钮本身恒红、不置灰。
  ///
  /// 2026-11-19 用户口径（逐字）：「重置密码的下一步按钮也是，直接红色，点击要有 toast
  /// 提示如果没有输入验证码」——不再靠"不可点"表达未填，点击给出明确提示；验证码合法才进
  /// 第二步。
  void _onNextPressed() {
    if (_verified) {
      unawaited(_submitPasswordReset());
      return;
    }
    if (!AuthInputRules.isVerificationCode(_code.text)) {
      widget.onNotice(widget.profileMessages.securityEnterCodeFirst);
      return;
    }
    setState(() {
      _verified = true;
      _error = null;
    });
  }

  Future<void> _submitPasswordReset() async {
    if (_submitting || _succeeded) return;
    final validPassword = AuthInputRules.isRegistrationPasswordValid(
      _password.text,
    );
    if (!validPassword || _password.text != _confirmation.text) {
      setState(() {
        _error = !validPassword
            ? widget.messages.invalidRegistrationPassword
            : widget.messages.passwordMismatch;
      });
      return;
    }
    _resetCancellation?.cancel();
    final cancellation = RequestCancellation();
    _resetCancellation = cancellation;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await widget.repository.resetCurrentPassword(
      verificationCode: _code.text,
      newPassword: _password.text,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_resetCancellation, cancellation)) return;
    _resetCancellation = null;
    switch (result) {
      case AuthActionSucceeded():
        // 密码已改：先告知再回登录页（用户口径 2026-10-10）。本地会话此刻已被
        // `RemoteAuthRepository` 清空且不会再续期，直接跳走用户不知道发生了什么；
        // 弹窗点掉后再由 `onSaved` 走「清栈回 /auth」。
        //
        // 2026-11-19 用户口径（逐字）：「为啥在这个弹窗，点击重新登录，会拉起一次键盘，
        // 然后瞬间关闭，然后到登录注册欢迎页」——弹窗关闭时系统会把焦点还给刚才的新密码
        // 输入框、把键盘重新顶起来，紧接着 `onSaved` 清栈跳登录页又把键盘收掉，读起来
        // 就是"闪一下"。处理与登录页协议弹窗（`AuthPage._ensureTermsAccepted`）同一套：
        // **先让键盘收完再弹窗**（焦点已清空，关闭时无处恢复，键盘不会被顶起）。
        FocusScope.of(context).unfocus();
        await Future<void>.delayed(const Duration(milliseconds: 180));
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _succeeded = true;
        });
        await showPasswordChangedDialog(
          context,
          title: widget.profileMessages.securityPasswordChangedTitle,
          message: widget.profileMessages.securityPasswordChangedBody,
          confirmLabel: widget.messages.reloginLabel,
          dialogKey: const ValueKey('profile-password-changed-dialog'),
          confirmKey: const ValueKey('profile-password-changed-confirm'),
        );
        if (!mounted) return;
        // 双保险：万一弹窗期间焦点又被还给输入框，导航前再收一次并显式隐藏系统键盘，
        // 不让它与「清栈回登录页」抢同一拍。
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(
          SystemChannels.textInput.invokeMethod<void>('TextInput.hide'),
        );
        widget.onSaved();
        return;
      case AuthActionFailed(:final failure):
        final presentation = widget.messages.present(failure);
        setState(() {
          _submitting = false;
          if (failure.kind == AuthFailureKind.invalidVerificationCode) {
            _verified = false;
            _error = presentation.message;
          } else if (failure.kind == AuthFailureKind.passwordWeak) {
            _error = presentation.message;
          }
        });
        widget.onFailure(failure);
        return;
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _codeCancellation?.cancel();
    _resetCancellation?.cancel();
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.profileMessages;
    // 验证码输入框与注册页 `AuthField` 同款：50dp 高、圆角 14、描边同色；
    // 2026-11-19 用户口径（逐字）：「输入框的大小，获取验证码的按钮大小要跟注册页面的一样」。
    const codeBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: Color(0xFFE5E7EB)),
    );
    return Column(
      children: [
        PasswordProgress(verified: _verified, messages: copy),
        const SizedBox(height: 18),
        Container(
          key: const ValueKey('profile-password-card'),
          // 2026-11-19 用户口径（逐字）：「卡片高度也是高了，输入框下面都有一些空白」——
          // 第二步卡 330 → **292**：两个 `AuthField`（50 + 13）×2 + 标题 / 副标题 /
          // 25dp 间距 + 48dp 按钮约 251dp（确认框带错误提示时约 253），占满 292 后
          // 密码框与按钮之间只剩约 9~11dp 的弹性留白，不再空一大段。
          // 第一步卡保持上一轮收过的 220。
          height: _verified ? 292 : 220,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _verified
                    ? copy.securitySetPasswordTitle
                    : copy.securityVerifyPhoneTitle,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: PetTextSize.pageTitle,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _verified
                    ? copy.securitySetPasswordCopy
                    : copy.securityCodeSentTo(widget.maskedPhone),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.micro,
                ),
              ),
              if (!_verified) ...[
                // 2026-11-19 用户口径（逐字）：「输入框离上面的文字和下面的按钮之间的
                // 间距不一样」——输入框上下各放一个 `Spacer`，两段留白自动等分，
                // 输入框在卡片里垂直居中；不再写死「上面 55.7、下面 18」的偏心间距。
                const Spacer(),
                Container(
                  // 50dp：与注册页 `AuthField` 的输入框同高（`Container(height: 50)`）。
                  height: 50,
                  // 2026-11-19 用户口径（逐字）：「输入框的高度真跟注册页一样吗」——
                  // 数值早已是 50 / 圆角 14，但注册页那枚在 50dp 外框上还压着一层
                  // `offset(0,5) / blur 13` 的柔和落影（`AuthField` 的非错误态），
                  // 少这层时同一高度会读作"更薄、更矮"；这里补上同一份落影（错误态同样
                  // 去掉），视觉厚度与注册页一致。
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _error == null
                        ? const [
                            BoxShadow(
                              color: Color.fromRGBO(93, 58, 43, 0.045),
                              offset: Offset(0, 5),
                              blurRadius: 13,
                            ),
                          ]
                        : const <BoxShadow>[],
                  ),
                  child: Stack(
                    children: [
                      // 2026-11-19 用户口径（逐字）：「输入框有时候点击输入框区域，但是无法
                      // 聚焦」——Stack 里的 TextField 原来按自身内容高（约 46dp）顶对齐，
                      // 底边 4dp 落到框外；`Positioned.fill` 让它撑满 50dp，
                      // 整框可点、描边 / 底色也覆盖到 50dp（与注册页等高）。
                      Positioned.fill(
                        child: TextField(
                          key: const ValueKey('profile-password-code'),
                          controller: _code,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          maxLines: 1,
                          onChanged: (_) => setState(() => _error = null),
                          // 2026-11-19 用户口径（逐字）：「输入框里面的文字大小也要一样哦」——
                          // 与注册页 `AuthField` 同档：正文 **15dp** / w400 / 行高 1.0；
                          // 同日先放大到 16、用户「现在有点太大了」后又收到 15。
                          style: const TextStyle(
                            color: Color(0xFF332B28),
                            fontSize: 15,
                            height: 1.0,
                            fontWeight: FontWeight.w400,
                            fontFamily: PetFonts.sans,
                          ),
                          decoration:
                              profileFieldDecoration(
                                // 2026-11-19 用户口径（逐字）：「输入框里面的提示文字不对，
                                // 要跟注册页一样」——注册页验证码框的 hint 是
                                // `codeFieldHint`（「请输入 6 位验证码」），这里不再用
                                // 账号与安全页的「短信验证码」。
                                hint: widget.messages.codeFieldHint,
                                error: _error,
                              ).copyWith(
                                // 填充色与注册页 `AuthField` 同一档（`PetColors.surface`，
                                // 不是纯白），同高同圆角下底色深浅也一致。
                                fillColor: PetColors.surface,
                                // hint 的文字大小也跟注册页一致（15dp / w400）。
                                hintStyle: const TextStyle(
                                  color: Color(0xFF4B5563),
                                  fontSize: 15,
                                  height: 1.0,
                                  fontWeight: FontWeight.w400,
                                  fontFamily: PetFonts.sans,
                                ),
                                border: codeBorder,
                                enabledBorder: codeBorder,
                                focusedBorder: codeBorder,
                                errorBorder: codeBorder.copyWith(
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD75B50),
                                  ),
                                ),
                                focusedErrorBorder: codeBorder.copyWith(
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD75B50),
                                  ),
                                ),
                                // 左 13 与注册页一致；右：按钮 76 + 输入框右沿 4。
                                contentPadding: const EdgeInsets.fromLTRB(
                                  13,
                                  15,
                                  80,
                                  15,
                                ),
                              ),
                        ),
                      ),
                      // 2026-10-29 用户口径（逐字）：「重置密码页面的获取验证码的按钮
                      // 改为跟注册页面一样的」——共享 3D 实体键 `AuthCodeButton`
                      // （42dp 主面 + 4dp 底座、圆角 12、字号 11）；宽度按注册页 **76**。
                      // 布局高 46（50dp 输入框里上下各留 2），按钮内部还有 2dp 的视觉
                      // 下移补偿，绘制后正好落在输入框的垂直中线上（与注册页同口径）。
                      // 2026-11-19 用户口径（逐字）：「怎么更下了」——上一版按"主面中心
                      // = 输入框中心"给了 top 5 / bottom 5，连底座一起看反而更往下；
                      // 这次按**整体绘制矩形**往上收：40dp 布局放在 top 2 / bottom 8，
                      // 内部 2dp 视觉补偿后绘制区落在 4~44（整体中心 24，略偏上），
                      // 红色主面 4~40，底部 4dp 底座收在 40~44，不再压着下沿。
                      Positioned(
                        right: 4,
                        top: 2,
                        bottom: 8,
                        child: AuthCodeButton(
                          buttonKey: 'profile-password',
                          width: 76,
                          height: 40,
                          label: _sendingCode
                              ? copy.securitySendingCode
                              : _resendSeconds != null
                              ? copy.securityResendIn(_resendSeconds!)
                              : copy.securityGetCode,
                          enabled: !_sendingCode && _resendSeconds == null,
                          onTap: _sendCode,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                const SizedBox(height: 25),
                // 2026-11-19 用户口径（逐字）：「设置新密码页面也是，新密码和确认新密码的
                // 输入框要使用跟注册页面一样的输入框和文案，一样要有密码的显示、隐藏和
                // 一键清除」——两步都换成注册页同一个 `AuthField`：50dp / 圆角 14、
                // hint 用注册页文案，`clearable` 挂 ✕、`trailing` 挂眼睛；
                // 原有 key（`profile-password-new` / `-confirm`）通过 `inputKey` 保留。
                AuthField(
                  fieldKey: 'profile-reset-password',
                  inputKey: const ValueKey('profile-password-new'),
                  label: widget.messages.setPasswordLabel,
                  controller: _password,
                  hint: widget.messages.setPasswordHint,
                  obscureText: !_passwordVisible,
                  clearable: true,
                  maxLength: 32,
                  onChanged: (_) => setState(() => _error = null),
                  messages: widget.messages,
                  trailing: AuthEyeButton(
                    showing: _passwordVisible,
                    onTap: () =>
                        setState(() => _passwordVisible = !_passwordVisible),
                    messages: widget.messages,
                  ),
                ),
                AuthField(
                  fieldKey: 'profile-reset-confirm',
                  inputKey: const ValueKey('profile-password-confirm'),
                  label: widget.messages.confirmPasswordLabel,
                  controller: _confirmation,
                  hint: widget.messages.confirmPasswordHint,
                  obscureText: !_confirmationVisible,
                  clearable: true,
                  maxLength: 32,
                  error: _error,
                  onChanged: (_) => setState(() => _error = null),
                  messages: widget.messages,
                  trailing: AuthEyeButton(
                    showing: _confirmationVisible,
                    onTap: () => setState(
                      () => _confirmationVisible = !_confirmationVisible,
                    ),
                    messages: widget.messages,
                  ),
                ),
              ],
              // 输入框与按钮之间也由等分 Spacer 吸收（未验证分支上下对称；已验证分支
              // 仍是「密码框 → 弹性留白 → 按钮」）。
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 48,
                // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
                // 2026-10-15「所有类似的自写珊瑚按钮都按新按钮规范做」）：这处 M3
                // `FilledButton` 没写 style，底色就是主题默认的
                // `colorScheme.primary = PetColors.coral`，同属本次范围。几何沿用原值
                // （铺满、48dp 可见高、M3 labelLarge 同档 [PetType.mainButton]），
                // 圆角并入规范的 [PetRadius.control]；M3 按钮没有按压缩放，故
                // `feedback: none`。`onPressed == null`（提交中 / 已完成）走共享按钮
                // 的米白禁用口径，文案与语义不跳。
                child: PetPrimaryActionButton(
                  key: const ValueKey('profile-password-next'),
                  // 2026-11-19 用户口径（逐字）：「重置密码的下一步按钮也是，直接红色，
                  // 点击要有 toast 提示如果没有输入验证码」——从白卡档回到珊瑚主行动；
                  // 验证码未填时不再禁用（点击由 `_onNextPressed` 弹 toast），提交中 /
                  // 成功仍保持红面、只关掉点击。
                  keepPrimaryFaceWhenDisabled: true,
                  label: _succeeded
                      ? copy.securityResetSucceeded
                      : _submitting
                      ? copy.securityResetting
                      : _verified
                      ? copy.securityFinishReset
                      : copy.securityNextStep,
                  onTap: _submitting || _succeeded ? null : _onNextPressed,
                  height: 48,
                  fontSize: PetTextSize.button,
                  feedback: PetPressFeedback.none,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PasswordProgress extends StatelessWidget {
  const PasswordProgress({
    required this.verified,
    required this.messages,
    super.key,
  });

  final bool verified;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('profile-password-progress'),
      height: 34,
      child: Row(
        children: [
          PasswordProgressStep(
            number: '1',
            label: messages.securityStepVerifyPhone,
            active: !verified,
            completed: verified,
          ),
          Expanded(
            child: Container(
              height: 1,
              color: verified
                  ? const Color(0xFF4397F7)
                  : const Color(0xFFE5E7EB),
            ),
          ),
          PasswordProgressStep(
            number: '2',
            label: messages.securitySetPasswordTitle,
            active: verified,
            completed: false,
          ),
        ],
      ),
    );
  }
}

class PasswordProgressStep extends StatelessWidget {
  const PasswordProgressStep({
    required this.number,
    required this.label,
    required this.active,
    required this.completed,
    super.key,
  });

  final String number;
  final String label;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final highlighted = active || completed;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: highlighted
                ? const Color(0xFF4397F7)
                : const Color(0xFFE5E7EB),
            shape: BoxShape.circle,
          ),
          child: Text(
            completed ? '✓' : number,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.micro,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: highlighted
                ? const Color(0xFF111827)
                : const Color(0xFF9D918A),
            fontSize: PetTextSize.micro,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard({
    required this.title,
    required this.copy,
    this.imageAsset,
    super.key,
  });

  final String title;
  final String copy;

  /// 顶部图标换成成品贴纸（自带底与图形）；为 null 时保持「桃色方块 + !」。
  ///
  /// 用户口径 2026-10-26：「注销账号页面顶部的图标换为跟入口一样的」——入口那行是
  /// [PetAssets.profileDeactivateIcon]（灰人像 + 红叉）。
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFF1E2DA)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          if (imageAsset case final asset?)
            Image.asset(
              asset,
              // 72dp：比原来的 58dp 方块大一档（用户口径 2026-10-26：「但是要大一些」）。
              width: 72,
              height: 72,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              cacheWidth: 216,
              excludeFromSemantics: true,
            )
          else
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                '!',
                style: TextStyle(
                  color: Color(0xFFD46349),
                  fontSize: PetTextSize.page,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: PetTextSize.pageTitle,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            copy,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

class DeactivationNotice extends StatelessWidget {
  const DeactivationNotice({required this.messages, super.key});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xF5FFFCF8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            messages.deactivationNoticeTitle,
            style: const TextStyle(
              fontSize: PetTextSize.bodyLarge,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            messages.deactivationNoticeBody,
            style: const TextStyle(
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}
