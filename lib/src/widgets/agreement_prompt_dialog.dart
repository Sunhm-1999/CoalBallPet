import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import 'pet_peek_card.dart';
import '../theme/pet_typography.dart';

/// 协议确认弹窗的统一视觉：与「请先同意用户协议和隐私协议」弹窗保持一致。
///
/// 正文里凡是 `《…》` 包裹的片段，在给了 [onTapDocument] 时会被渲染成**可点链接**
/// （珊瑚色 + 下划线），点击回调带上书名号里的名字（如「用户协议」「隐私协议」）；
/// 没给回调的既有调用点（余额不足、增购毛球等）渲染结果与改动前一致。
///
/// [artAsset] 非空时，**整张卡的外观**改由那张「萌宠探头」奶油卡模板素材提供（登录 / 注册页
/// 的协议提示走这一支）：上沿的猫狗探头与奶油卡面都来自素材，标题 / 正文 / 两个按钮摆进卡面
/// 的空白区；为空时保持原来的暖白卡面（「我的」页协议入口、增购毛球等调用点不受影响）。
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
    this.artAsset,
    this.artOpaqueBottom,
    this.artMaxWidth = defaultArtMaxWidth,
    this.artContentTop,
    this.artFooterBottom,
    this.artContentTopAligned = false,
    this.artSplitHeader = false,
    this.artHeaderTop = 0,
    this.titleFontSize = PetType.section,
    this.bodyFontSize = PetType.label,
    this.bodyColor,
    this.cancelInk,
    this.artContentInsetX,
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

  /// 「萌宠探头」奶油卡模板素材（透明底，卡片区之外透明）。非空即走"素材当卡片"那一支，
  /// 见类注释；为空 = 原暖白卡面。
  final String? artAsset;

  /// 素材的不透明下沿比例（同族模板的构图略有差异，见 [PetPeekCard.artOpaqueBottom]）；
  /// 为空时用 `PetPeekCard.defaultOpaqueBottom`。
  final double? artOpaqueBottom;

  /// 素材卡的最大宽度 / 标题 / 正文 / 按钮字号。
  ///
  /// 2026-10-27 用户口径：「有点太小了，然后里面的文案尺寸太大」——会员协议那一支把卡
  /// 放大一档、三处字号各降一档；其它调用点走默认值（360 / 20 / 14 / 16），逐像素不变。
  final double artMaxWidth;
  final double titleFontSize;
  final double bodyFontSize;

  /// 正文色覆盖；为 null 时用 [PetColors.textSecondary]。
  ///
  /// 2026-10-30 用户口径：「小文案的颜色不对」——默认次级字色是灰绿（#5F7568），压在
  /// 奶油黄卡面上偏冷；奶油卡里的弹窗（登录引导）传 [PetColors.text] 换成暖墨色。
  final Color? bodyColor;

  /// 取消按钮文字色覆盖；为 null 时走 [PetDialogActionButton] 的默认值。
  final Color? cancelInk;

  /// 素材卡内容区上边距（占卡高比例）；为空时走 [PetPeekCard.defaultContentTop]。
  final double? artContentTop;

  /// 素材卡 footer（按钮行）距卡面下沿的比例；为空时走
  /// [PetPeekCard.defaultFooterBottom]。
  final double? artFooterBottom;

  /// 素材卡内容是否贴内容区顶部排（默认垂直居中）。
  final bool artContentTopAligned;

  /// 素材卡是否走「标题贴顶 + 正文居中 + 按钮钉底」三段布局（2026-11-20 用户口径：
  /// 「中间的文案要在标题和按钮之间居中」）。
  final bool artSplitHeader;

  /// 三段布局时标题上方额外留白（占卡高比例）。
  final double artHeaderTop;

  /// 素材卡内容左右内缩（相对卡宽）；为 null 时走 [PetPeekCard] 的 0.135。
  ///
  /// 2026-10-30 用户口径：「第二行文案不要换行」——登录引导卡的文字比协议卡短，
  /// 收窄内缩一档、给正文多留几个字的宽度。
  final double? artContentInsetX;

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

  /// 素材卡默认最大宽度（登录页协议提示 / 断网接管卡沿用的原值）。
  static const double defaultArtMaxWidth = 360;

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

  /// 素材卡的比例、内容内缩与起点都在 [PetPeekCard] 里（2026-10-20 起由协议弹窗与
  /// 断网接管卡共用一份几何；原先四个私有常量就放在这里）。
  ///
  /// ⚠ 用户口径 2026-10-16 两条仍适用于这里的用法：①「注册、忘记密码提醒需要同意协议的
  /// 弹窗…里面的文字怎么都在弹窗上面的宠物脸上了」——内容起点必须放进卡面内，不能压在
  /// 探头出来的猫狗脸上；②「里面文字和按钮排版太难受了」——容器比例按「图顶到卡面下沿」
  /// 取，底图按宽铺满 + 顶部对齐。
  double get _artMaxWidth => widget.artMaxWidth;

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
    final art = widget.artAsset;
    return Dialog(
      key: widget.dialogKey,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: PetType.withFixedTextScaling(
        context: context,
        child: ConstrainedBox(
          // 素材卡比原卡宽一档：卡面内的空白区要放得下并排两个按钮。
          constraints: BoxConstraints(
            maxWidth: art == null ? 340 : _artMaxWidth,
          ),
          child: art == null ? _plainCard() : _artCard(art),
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

  /// 素材当卡片：整张图铺满（上沿猫狗探头 + 奶油卡面），内容摆进卡面空白区。
  ///
  /// 几何与裁切都在 [PetPeekCard]（断网接管卡共用同一份，2026-10-20 收敛）。
  Widget _artCard(String art) {
    final opaqueBottom = widget.artOpaqueBottom;
    return PetPeekCard(
      artAsset: art,
      artOpaqueBottom: opaqueBottom ?? PetPeekCard.defaultOpaqueBottom,
      contentTop: widget.artContentTop ?? PetPeekCard.defaultContentTop,
      footerBottom: widget.artFooterBottom ?? PetPeekCard.defaultFooterBottom,
      contentTopAligned: widget.artContentTopAligned,
      contentInsetX:
          widget.artContentInsetX ?? PetPeekCard.defaultContentInsetX,
      header: widget.artSplitHeader ? _titleText() : null,
      headerTop: widget.artHeaderTop,
      content: widget.artSplitHeader
          ? _bodyText()
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [_titleText(), const SizedBox(height: 8), _bodyText()],
            ),
      footer: _actions(),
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
