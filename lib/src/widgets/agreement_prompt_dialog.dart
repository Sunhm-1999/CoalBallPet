import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import '../theme/pet_typography.dart';

/// 协议确认弹窗的统一视觉：与「请先同意用户协议和隐私协议」弹窗保持一致。
///
/// 正文里凡是 `《…》` 包裹的片段，在给了 [onTapDocument] 时会被渲染成**可点链接**
/// （珊瑚色 + 下划线），点击回调带上书名号里的名字（如「用户协议」「隐私协议」）；
/// 没给回调的既有调用点（余额不足、增购毛球等）渲染结果与改动前一致。
///
/// 紧凑按钮排布时每枚按钮的宽度（登录引导弹窗用）。
///
/// 2026-10-30 用户口径：「取消和去登录按钮有点太宽了」→「还有点宽按钮」→
/// 「这不对，而且两个按钮不一样宽了，左右」——两枚必须**等宽**，整体左右再收窄：
/// 84 → **76dp**（「去登录」三个 16 号字约 50dp，两侧各留约 13dp）。
const double _compactActionWidth = 88;

/// 弹窗两枚按钮的**总高**：取消（扁平面片）与各弹窗既有口径一致（46dp）。
const double _actionHeight = 46;

/// 确定（珊瑚 3D 键）的总高：`PetSolidActionFace` 让出 4dp 底座，可见主面 =
/// 总高 − 4。要让它的**可见面**和取消一样高（46dp），总高就得给 50
/// （2026-11-23 用户口径：「确定要和取消高度一样」）。
const double _primaryActionHeight = _actionHeight + 4;

class AgreementPromptDialog extends StatefulWidget {
  const AgreementPromptDialog({
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.confirmLabel,
    this.onTapDocument,
    this.linkUnderline = true,
    this.titleFontSize = PetType.section,
    this.bodyFontSize = PetType.label,
    this.bodyColor,
    this.cancelInk,
    this.compactActions = false,
    this.actionFontSize = PetType.body,
    this.actionFontWeight,
    this.dialogKey,
    this.cancelKey,
    this.confirmKey,
    super.key,
  });

  final String title;
  final String body;
  final String cancelLabel;
  final String confirmLabel;

  /// 正文里 `《…》` 的点击回调（参数是书名号里的名字）。为空 = 正文按纯文本渲染。
  final void Function(String name)? onTapDocument;

  /// 可点片段是否画下划线。
  ///
  /// 默认 true ＝ 其余调用点（「我的」页协议入口、增购毛球等）视觉不变；登录页
  /// 协议提示按用户口径 2026-10-12 传 false，只靠珊瑚色 + 更高字重区分链接。
  final bool linkUnderline;

  /// 标题 / 正文字号。
  final double titleFontSize;
  final double bodyFontSize;

  /// 正文色覆盖；为 null 时用 [PetColors.textSecondary]。
  ///
  /// 2026-10-30 用户口径：「小文案的颜色不对」——默认次级字色是灰绿（#5F7568），压在
  /// 奶油黄卡面上偏冷；奶油卡里的弹窗（登录引导）传 [PetColors.text] 换成暖墨色。
  final Color? bodyColor;

  /// 取消按钮文字色覆盖；为 null 时走 [PetDialogActionButton] 的默认值。
  final Color? cancelInk;

  /// 按钮行是否用**紧凑居中**排布（每枚固定宽、不铺满整行）。
  ///
  /// 2026-10-30 用户口径：「弹窗里面的取消和去登录按钮有点太宽了」——登录引导弹窗的
  /// 文案很短，两枚等分整行显得空；协议弹窗文案长，仍走默认的等分铺满。
  final bool compactActions;

  final double actionFontSize;

  /// 按钮文字字重覆盖；为 null 时走 [PetDialogActionButton] 的默认 w800。
  ///
  /// 2026-10-30 用户口径：「取消预约弹窗里，暂不取消和取消预约不要加粗」——
  /// 个别弹窗传 w500。
  final FontWeight? actionFontWeight;

  final Key? dialogKey;
  final Key? cancelKey;
  final Key? confirmKey;

  @override
  State<AgreementPromptDialog> createState() => _AgreementPromptDialogState();
}

class _AgreementPromptDialogState extends State<AgreementPromptDialog> {
  /// 每个可点片段一个 recognizer，必须随组件销毁释放（Flutter 的硬要求）。
  final List<TapGestureRecognizer> _documentRecognizers = [];

  static final RegExp _documentPattern = RegExp(r'《([^》]+)》');

  /// 正文样式：与改动前**逐字相同**（含 decoration: none —— 它压在 Dialog 主题之上）。
  TextStyle get _bodyStyle => TextStyle(
    color: widget.bodyColor ?? PetColors.textSecondary,
    decoration: TextDecoration.none,
    fontSize: widget.bodyFontSize,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.medium,
    letterSpacing: 0,
  );

  /// 可点片段：加链接色与下划线，字号 / 行高沿用正文（字重提一档让链接更明确）。
  TextStyle get _linkStyle => TextStyle(
    color: PetColors.coral,
    decoration: TextDecoration.underline,
    decorationColor: PetColors.coral,
    fontSize: widget.bodyFontSize,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.heavy,
    letterSpacing: 0,
  );

  /// 不画下划线的同款链接样式（[AgreementPromptDialog.linkUnderline] 为 false 时用）。
  ///
  /// `decoration: none` 是**显式覆盖**：正文样式本来就靠它压在 Dialog 主题之上，
  /// 这里同理 —— 不写就会被主题的装饰继承下来。
  TextStyle get _linkStylePlain => TextStyle(
    color: PetColors.coral,
    decoration: TextDecoration.none,
    fontSize: widget.bodyFontSize,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.heavy,
    letterSpacing: 0,
  );

  @override
  void dispose() {
    for (final recognizer in _documentRecognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  /// 把正文按 `《…》` 拆成富文本；没有回调时原样返回一段纯文本。
  TextSpan _buildBody() {
    final onTapDocument = widget.onTapDocument;
    if (onTapDocument == null) {
      return TextSpan(text: widget.body, style: _bodyStyle);
    }
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _documentPattern.allMatches(widget.body)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(
            text: widget.body.substring(cursor, match.start),
            style: _bodyStyle,
          ),
        );
      }
      final name = match.group(1)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () => onTapDocument(name);
      _documentRecognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: match.group(0),
          style: widget.linkUnderline ? _linkStyle : _linkStylePlain,
          recognizer: recognizer,
        ),
      );
      cursor = match.end;
    }
    if (cursor < widget.body.length) {
      spans.add(
        TextSpan(text: widget.body.substring(cursor), style: _bodyStyle),
      );
    }
    return TextSpan(style: _bodyStyle, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: widget.dialogKey,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: PetType.withFixedTextScaling(
        context: context,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: _plainCard(),
        ),
      ),
    );
  }

  /// 原外观：暖白卡面 + 54dp 爪印圆角块 + 标题 / 正文 / 两个按钮。
  Widget _plainCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: const Color(0xFFF1E3DA)),
        boxShadow: PetShadows.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              PetAssets.appIcon,
              width: 54,
              height: 54,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 14),
          _titleText(),
          const SizedBox(height: 8),
          _bodyText(),
          const SizedBox(height: 22),
          _actions(),
        ],
      ),
    );
  }

  Widget _titleText() {
    return Text(
      widget.title,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: PetColors.text,
        decoration: TextDecoration.none,
        fontSize: widget.titleFontSize,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
        letterSpacing: 0,
      ),
    );
  }

  Widget _bodyText() {
    return Text.rich(
      _buildBody(),
      key: const ValueKey('agreement-prompt-body'),
      textAlign: TextAlign.center,
    );
  }

  Widget _actions() {
    // 2026-11-23 用户口径（逐字）：「请阅读并同意协议的提示弹窗里，确定的按钮高度和
    // 取消不一样」→ 复核后（「我的意思是确定要和取消高度一样」）：取消保持**扁平面片**
    // 不动，把**确定**的可见面拉到和取消一样高。
    //
    // 几何账：取消是扁平面片，可见面 = 总高 = 46dp；确定是珊瑚 3D 键，
    // `PetSolidActionFace` 会把总高让出 4dp 底座（可见主面 = 总高 − 4），
    // 所以确定按 [_primaryActionHeight]（50）给，主面才是 46——两枚并排时
    // 可见面等高、顶边对齐（下面的底座只在确定那侧，读作按键厚度）。
    final cancel = PetDialogActionButton(
      height: _actionHeight,
      fontSize: widget.actionFontSize,
      fontWeight: widget.actionFontWeight ?? PetTextWeight.heavy,
      inkColor: widget.cancelInk,
      key: widget.cancelKey,
      label: widget.cancelLabel,
      onTap: () => Navigator.pop(context, false),
    );
    final confirm = PetDialogActionButton(
      height: _primaryActionHeight,
      fontSize: widget.actionFontSize,
      fontWeight: widget.actionFontWeight ?? PetTextWeight.heavy,
      key: widget.confirmKey,
      label: widget.confirmLabel,
      primary: true,
      onTap: () => Navigator.pop(context, true),
    );
    if (widget.compactActions) {
      // 两枚等宽、整体居中（不再等分铺满卡面）；高度语义与上面同一条。
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: _compactActionWidth, child: cancel),
          const SizedBox(width: 10),
          SizedBox(width: _compactActionWidth, child: confirm),
        ],
      );
    }
    // 顶边对齐：确定的可见主面（46）与取消（46）同高同起，底座落在下面。
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: cancel),
        const SizedBox(width: 10),
        Expanded(child: confirm),
      ],
    );
  }
}
