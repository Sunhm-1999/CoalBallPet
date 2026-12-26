import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 一行文案里带**可点协议名**的富文本：`text` 里的那一段 [linkText] 用 [linkStyle]
/// 渲染成链接（点了回调 [onLinkTap]），其余部分用 [style] 当纯文本。
///
/// 2026-11-28 收敛（§58）：四个付费面都要「协议名可点开 H5」——
/// 专属形象支付浮层 / 专属形象解锁底栏走
/// `widgets/payment_service_agreement_row.dart`，全能 AI 开通页与云存储支付底栏的
/// **自有版式**直接用本组件。链接区段的识别器创建与销毁只写在这一份里。
///
/// [linkText] 为空、或压根没出现在 [text] 里 ⇒ 等价于一个普通 [Text]（连识别器都不建）。
class AgreementLinkText extends StatefulWidget {
  const AgreementLinkText({
    required this.text,
    required this.style,
    required this.linkStyle,
    this.linkText,
    this.onLinkTap,
    this.textScaler,
    this.maxLines,
    this.overflow,
    super.key,
  });

  /// 完整文案（如「阅读并同意《服务协议》」）。
  final String text;

  /// 纯文本部分的样式（链接段换成 [linkStyle]，字号 / 行高由调用方各自给）。
  final TextStyle style;

  /// 链接段样式（调用方给：珊瑚色 + 下划线 + 提一档字重）。
  final TextStyle linkStyle;

  /// [text] 里要渲染成链接的那一段原文（中英各一份，必须与 [text] 里逐字一致）。
  final String? linkText;

  /// 点协议链接：打开协议页面。为空 = 不渲染链接。
  final VoidCallback? onLinkTap;

  final TextScaler? textScaler;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  State<AgreementLinkText> createState() => _AgreementLinkTextState();
}

class _AgreementLinkTextState extends State<AgreementLinkText> {
  /// 链接段的手势识别器（必须随 State 一起销毁，Flutter 的硬要求）。
  TapGestureRecognizer? _recognizer;

  /// 链接段在 [AgreementLinkText.text] 里的区间；`-1` = 这一段没有链接。
  int _start = -1;
  int _end = -1;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant AgreementLinkText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.linkText != widget.linkText ||
        oldWidget.onLinkTap != widget.onLinkTap) {
      _sync();
    }
  }

  @override
  void dispose() {
    _recognizer?.dispose();
    super.dispose();
  }

  /// 按当前的 text / linkText / onLinkTap 重算链接区间与识别器（旧的那支一律先销毁）。
  void _sync() {
    _recognizer?.dispose();
    _recognizer = null;
    _start = -1;
    _end = -1;
    final linkText = widget.linkText;
    final onLinkTap = widget.onLinkTap;
    if (linkText == null || linkText.isEmpty || onLinkTap == null) return;
    final start = widget.text.indexOf(linkText);
    if (start < 0) return;
    _start = start;
    _end = start + linkText.length;
    _recognizer = TapGestureRecognizer()..onTap = onLinkTap;
  }

  @override
  Widget build(BuildContext context) {
    final recognizer = _recognizer;
    if (recognizer == null) {
      return Text(
        widget.text,
        style: widget.style,
        textScaler: widget.textScaler,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
      );
    }
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          if (_start > 0) TextSpan(text: widget.text.substring(0, _start)),
          TextSpan(
            text: widget.text.substring(_start, _end),
            style: widget.linkStyle,
            recognizer: recognizer,
          ),
          if (_end < widget.text.length)
            TextSpan(text: widget.text.substring(_end)),
        ],
      ),
      textScaler: widget.textScaler,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );
  }
}
