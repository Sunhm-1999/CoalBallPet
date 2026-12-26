import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content_safety.dart';
import 'furball_toast.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

/// 宠物昵称上限（按字素簇计数，与输入框计数器、保存校验同一口径）。
///
/// 四处宠物昵称输入框同源：建档两处走 [PetNameField]，「我的-宠物详情」与
/// 「宠物设置」两处的原生 `TextField` 直接读本常量与 [PetNameInputFormatter]。
const int petNameMaxLength = 12;

/// 昵称是否超过上限（按字素簇计数，与输入框计数器同源）。
bool petNameTooLong(String value) => value.characters.length > petNameMaxLength;

/// 昵称输入框的「超出上限」检测（用户口径：超长提示重填，不静默截断）。
///
/// 超长**不截断**：内容照旧留在输入框里，用户能看见自己填了什么，配合宿主弹的
/// 「宠物名称过长，请重新填写」重填；真正拦住提交的是各页保存时的
/// [petNameTooLong] 校验。只在「从不超长变成超长」那一次回调 [onOverflow]，
/// 免得连续敲字时反复弹同一条提示。
///
/// 正在拼写的那段（IME composing，如拼音串）不计入：它不是最终内容，而拼音串
/// 通常比最终汉字串长，计进去会在用户还没选词时就误报「过长」。
class PetNameInputFormatter extends TextInputFormatter {
  const PetNameInputFormatter({required this.onOverflow});

  final VoidCallback onOverflow;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (_committedLength(newValue) > petNameMaxLength &&
        _committedLength(oldValue) <= petNameMaxLength) {
      onOverflow();
    }
    return newValue;
  }

  /// 除正在拼写的那段以外的字数（没有拼写时就是整段文字的长度）。
  static int _committedLength(TextEditingValue value) {
    final composing = value.composing;
    if (!composing.isValid ||
        composing.isCollapsed ||
        composing.end > value.text.length) {
      return value.text.characters.length;
    }
    return value.text.substring(0, composing.start).characters.length +
        value.text.substring(composing.end).characters.length;
  }
}

class PetNameField extends StatelessWidget {
  const PetNameField({
    required this.controller,
    required this.inputKey,
    required this.counterKey,
    required this.overflowMessage,
    this.shellKey,
    super.key,
  });

  /// 宠物昵称上限（按字素簇计数，与计数器口径一致）。
  static const int maxLength = petNameMaxLength;

  final TextEditingController controller;
  final Key inputKey;
  final Key counterKey;

  /// 输入超过 [maxLength] 时弹的提示文案：按各处自己的文案表传
  /// （`FirstUseMessageCatalog.petNameTooLong` /
  /// `ProfileMessageCatalog.petNameTooLong`），四处输入框同一句。
  final String overflowMessage;
  final Key? shellKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: shellKey,
      height: 51,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SizedBox(
                height: 51,
                child: TextField(
                  key: inputKey,
                  controller: controller,
                  maxLength: maxLength,
                  // 超长不再静默截断（截断后用户根本看不到自己填超了，也就无从
                  // 「重新填写」）：`none` 让内容留在框里，提示由下面的
                  // `PetNameInputFormatter` 弹，提交由各页保存校验拦住。
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  inputFormatters: [
                    PetNameInputFormatter(
                      onOverflow: () =>
                          showFurballToast(context, message: overflowMessage),
                    ),
                  ],
                  maxLines: 1,
                  textAlignVertical: TextAlignVertical.center,
                  strutStyle: const StrutStyle(
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    forceStrutHeight: true,
                  ),
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.regular,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.fromLTRB(14, 12, 10, 0),
                  ),
                ),
              ),
            ),
            // 计数器不再套固定槽宽：满字数文案是 `12/12`（比旧的 `0/4` 多两个字素），
            // 定宽会在窄屏/宽字形字体下换行截断。改成天然宽度后它仍贴在输入框右侧
            // 同一位置（右边界固定为末尾间距之前），只是抢空间时由输入框
            // [Expanded] 自动让位。
            IgnorePointer(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, child) {
                  final length = value.text.characters.length;
                  return Text(
                    '$length/$maxLength',
                    key: counterKey,
                    textAlign: TextAlign.right,
                    strutStyle: const StrutStyle(
                      fontSize: PetTextSize.caption,
                      height: 1,
                      forceStrutHeight: true,
                    ),
                    style: TextStyle(
                      color: length >= maxLength
                          ? const Color(0xFFDD6C54)
                          : const Color(0xFFAA948A),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.fixed,
                      fontWeight: PetTextWeight.bold,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}

/// 宠物昵称的客户端内容安全预检（创建 / 保存前调用）。
///
/// 背景：OPPO 应用市场以「宠物昵称可直接填国家领导人姓名」判定内容安全违规，
/// 对应用做驳回处理。这里按 UGC 通用口径做本地预检：命中即由调用方提示并
/// **中止创建 / 保存**，不让违规昵称落库、出现在首页、分享卡片等公开展示位。
///
/// **词库与匹配规则不在本文件**（2026-11-16 起）：宠物昵称与专属形象的名字是同一类
/// 8~12 字短名，两边共用 [shortNameContainsSensitive]（`data/content_safety.dart`），
/// 服务端对应 `furball_home_server/common/contentsafety`。三处必须同批维护，否则会出现
/// 一端放行、一端拒绝的漂移。这里只保留宠物域的入口名，方便四个昵称输入框按语义调用。
///
/// 注意：客户端预检不是安全边界——服务端会独立审核；词库是静态子集，
/// 未命中不代表昵称合规。
bool petNameContainsSensitive(String value) =>
    shortNameContainsSensitive(value);
