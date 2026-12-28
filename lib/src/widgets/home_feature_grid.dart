import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'home_auto_advance.dart';
import 'home_card_frame.dart';
import 'pet_accent_capsule.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 「问问毛球」整宽入口卡的高度（逻辑像素）：
/// 胶囊 + 高亮描述 + 输入框 + 建议问题 四段，建议问题紧贴输入框下方。
const _askCardHeight = 158.0;

/// 输入框高度、发送按钮边长与建议问题胶囊高度。
const _askFieldHeight = 44.0;
const _askSendSize = 34.0;
const _askChipHeight = 28.0;

/// 养宠问答卡**标题行**（图标 + 标题）相对卡片内容区的左移量。
///
/// 用户口径 2026-10-26：在「三卡图标左对齐」之后又连着两轮说「稍微往右移动一些」——
/// 现在只把这一行右移 6dp，输入框与建议问题仍贴卡片的 15dp 内边距。
const double _askTitleInset = 6;

/// 输入框里自动打字的示例问题文字。
const _askTypingStyle = TextStyle(
  color: PetColors.homeEntryAskInk,
  fontSize: PetTextSize.label,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.medium,
);

/// 输入框里的打字光标。
const _askCaretStyle = TextStyle(
  color: PetColors.homeEntryAskDeep,
  fontSize: PetTextSize.label,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.regular,
);

/// 建议问题小胶囊文字（扁平口径的 soft 档前景色）。
/// 建议胶囊的文字：这张卡自己的冷调墨色。
///
/// 用户口径 2026-10-20（选方案 A「本卡专用半透明白」）：卡面是冷调浅青白
/// （`homeEntryAskCardStart #EEF8FA` → `homeEntryCardSurfaceEnd #FFFDFB`），文字因此
/// 回到本卡既有的 `homeEntryAskInk`，与卡内输入框（`_askTypingStyle`）同一支墨色。
const _askChipStyle = TextStyle(
  color: PetColors.homeEntryAskInk,
  fontSize: PetTextSize.micro,
  height: PetTextHeight.title,
  fontWeight: PetTextWeight.medium,
);

/// 「问问毛球」入口卡的数据槽位。
///
/// 这张卡是「输入框」式入口（自动打字的示例问题 + 发送按钮 + 建议问题），
/// 信息结构与普通入口卡不同，因此单独一个槽位类型。
final class HomeAskEntry {
  const HomeAskEntry({
    required this.id,
    required this.pillLabel,
    required this.pillCaption,
    required this.questions,
    required this.suggestions,
    required this.semanticLabel,
    required this.onAsk,
  });

  final String id;

  /// 左上胶囊标签（如「养宠问答」）。
  final String pillLabel;

  /// 胶囊标签下的一行高亮描述（说给担心的养宠人听）。
  final String pillCaption;

  /// 输入框里自动打字的示例问题（循环「输入 → 删除 → 换下一句」）。
  final List<String> questions;

  /// 输入框下方的建议问题（点击直接带着问题进问答页）。
  final List<String> suggestions;

  final String semanticLabel;

  /// 进问答页：带问题预填；传 null 表示只打开页面（点整卡时用）。
  final ValueChanged<String?> onAsk;
}

/// 首页功能入口区：养宠问答入口卡。
///
/// 组件不承担业务状态，展示值由首页按 provider 计算后传入。
class HomePetFeatureGrid extends StatelessWidget {
  const HomePetFeatureGrid({
    this.ask,
    this.frosted = false,
    this.edgeStyle = HomeCardEdgeStyle.frostedGlass,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  /// 数据源未装配时传 null，整块入口不渲染。
  final HomeAskEntry? ask;

  /// 毛球小屋卡片毛玻璃：与首页其余卡片同一开关。
  final bool frosted;

  /// 毛玻璃开启时使用的边缘风格（与首页其余卡片同源）。
  final HomeCardEdgeStyle edgeStyle;

  /// 首页文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    if (ask case final entry?) {
      return _AskEntryCard(
        entry: entry,
        frosted: frosted,
        edgeStyle: edgeStyle,
      );
    }
    return const SizedBox.shrink();
  }
}

/// 入口卡外壳：按压反馈的统一包裹。
class _EntryCardShell extends StatelessWidget {
  const _EntryCardShell({
    required this.id,
    required this.semanticLabel,
    required this.onTap,
    required this.borderRadius,
    required this.child,
  });

  final String id;
  final String semanticLabel;

  /// 整卡点击；null 表示当前卡面不可点（如擂台卡还在加载）。
  final VoidCallback? onTap;

  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      key: ValueKey('home-feature-$id'),
      borderRadius: borderRadius,
      semanticLabel: semanticLabel,
      clip: false,
      onTap: onTap,
      child: child,
    );
  }
}

/// 问问毛球卡：整宽「输入框」式入口——左上胶囊标签 + 输入框（自动打字的示例
/// 问题 + 发送按钮）+ 一行建议问题小胶囊。
///
/// 输入框是**装饰态**：自动「输入 → 停顿 → 删除 → 换下一句」循环。点整卡、
/// 发送按钮或建议问题都进问答页；按钮与建议问题会把对应的问句带过去预填。
class _AskEntryCard extends StatelessWidget {
  const _AskEntryCard({
    required this.entry,
    required this.frosted,
    required this.edgeStyle,
  });

  final HomeAskEntry entry;
  final bool frosted;
  final HomeCardEdgeStyle edgeStyle;

  @override
  Widget build(BuildContext context) {
    return _EntryCardShell(
      id: entry.id,
      semanticLabel: entry.semanticLabel,
      onTap: () => entry.onAsk(null),
      borderRadius: PetRadius.card,
      child: HomeCardFrame(
        style: frosted ? edgeStyle : HomeCardEdgeStyle.plain,
        radius: PetRadius.card,
        height: _askCardHeight,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PetColors.homeEntryAskCardStart,
            PetColors.homeEntryCardSurfaceEnd,
          ],
          stops: [0, 0.62],
        ),
        auroraColors: [
          PetColors.homeEntryAskAuroraStart,
          PetColors.homeEntryAskAuroraMid,
          PetColors.homeEntryAskAuroraEnd,
        ],
        plainBorder: Border.all(color: PetColors.homeEntryCardBorder),
        // 本卡**不落投影**（用户口径 2026-10-14：「问问卡那么暗，四周好像还有
        // 阴影，去掉」）：卡面是半透玻璃（极光色相 + 0.22 白釉），铺在卡形状底下的
        // 那圈影会从卡面底下**透上来**把整张卡压暗——同一组影落在相邻的满铺素材卡
        // 上只是「浮起来的厚度」，在这张浅色卡上却直接读成「卡面是灰的」。去掉后
        // 卡面因此亮一档；卡与页底的轮廓仍由玻璃高光边（`HomeLiquidGlassRim`，随
        // `edgeStyle` 给）负责，不靠影分界。
        baseShadows: const [],
        paperLayers: 0,
        // **不透明卡面档**（用户口径 2026-10-15：「养宠问答、毛球运动健康的卡片太透明了，
        // 且太模糊了，还有阴影效果，导致很不好，请优化一下」）。
        //
        // 白釉拉满 ⇒ `HomeCardFrame` 换成一层不透明卡面（取上面那条实色渐变
        // `homeEntryAskCardStart` → `homeEntryCardSurfaceEnd`），而那层 aurora 光斑与
        // `BackdropFilter` 实时背景模糊**整块不挂**（见 `home_card_frame.dart` 的
        // `_opaqueSurface` 分支）。卡面因此从"页面底透上来又被糊开"的冷灰玻璃
        // （真机采样 rgb(229,235,236)，同一张卡上还能看到一块块深浅不一的灰斑）变成
        // 一块干净的浅白实色面。
        //
        // 前两轮（2026-10-14「太暗」→ 白釉 0.36 / 极光 0.44）都是在**半透玻璃里尽量
        // 提亮**，用户复核后仍嫌"透 + 糊"，这一轮直接换档；[glassAuroraAlpha] 随之
        // 不再传（这一档根本不挂极光层，传了是死参数）。
        glassSurfaceOpacity: PetColors.homeCardWhiteSurfaceOpacity,
        stackFit: StackFit.expand,
        child: Padding(
          // 2026-10-26 用户口径：先「养宠问答的图标应该和任务中心左对齐」
          // （左 14 → 15）；随后两轮「稍微往右移动一些」→「再稍微移动一次」改成
          // **只把标题那一行右移 6dp**（见下面的 `_askTitleInset`），输入框与建议问题
          // 仍贴卡片的 15dp 内边距，所以卡片自身的左内边距保持 15。
          padding: const EdgeInsets.fromLTRB(15, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 用户口径 2026-10-26：「养宠问答前面的图标换一下，然后养宠问答变为标题，
              // 大一些，然后前面的图标也大一些，然后去掉下面的毛孩子那一行文案」——
              // 原来的「胶囊 + 副标题」收成一行：大图标（28dp）+ 大标题（16 号 w900），
              // 副标题整行删除。
              Padding(
                // 用户口径 2026-10-26（两轮「稍微往右移动一些」）：**只把图标 + 标题
                // 这一行**右移 `_askTitleInset`，输入框与建议问题不动。
                padding: const EdgeInsets.only(left: _askTitleInset),
                child: Row(
                  key: ValueKey('home-feature-ask-title-${entry.id}'),
                  children: [
                    // 2026-12-28 用户口径（「把这个图片图标换成icon图标」）：
                    // 标题行图标改为单色矢量图标，34dp 图标位与标题起点保持不动。
                    SizedBox.square(
                      dimension: 34,
                      child: Center(
                        child: MiuixIcon(
                          vector: MiuixIcons.os4.help,
                          size: 30,
                          tint: PetColors.homeEntryAskDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        entry.pillLabel,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.bodyLarge,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              _TypingAskField(
                id: entry.id,
                questions: entry.questions,
                onAsk: entry.onAsk,
              ),
              // 建议问题紧跟在输入框下方（近但不贴上），不做到底对齐，
              // 否则窄卡上会被拉开一大截。
              const SizedBox(height: PetSpacing.s2),
              _AskSuggestionChips(
                id: entry.id,
                suggestions: entry.suggestions,
                onAsk: entry.onAsk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 输入框：星芒图标 + 自动打字的示例问题 + 右侧发送按钮。
///
/// 打字节拍由 [homeCardMotionEnabled] 门控（减少动态效果 / 退后台 / 非本 Tab
/// 不推进）；关闭动态效果时静态展示第一句完整文案。
class _TypingAskField extends ConsumerStatefulWidget {
  const _TypingAskField({
    required this.id,
    required this.questions,
    required this.onAsk,
  });

  final String id;
  final List<String> questions;
  final ValueChanged<String?> onAsk;

  @override
  ConsumerState<_TypingAskField> createState() => _TypingAskFieldState();
}

class _TypingAskFieldState extends ConsumerState<_TypingAskField> {
  /// 打字节拍：每题「逐字输入 → 停顿 → 逐字删除 → 换下一句」，整体放慢一档
  /// （160ms/字 + 3.2s 停顿），避免首页一直抢注意力。
  static const _tick = Duration(milliseconds: 160);
  static const _holdTicks = 20;

  Timer? _timer;
  int _index = 0;
  int _chars = 0;
  bool _deleting = false;
  int _held = 0;

  String get _current =>
      widget.questions.isEmpty ? '' : widget.questions[_index];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  @override
  void didUpdateWidget(covariant _TypingAskField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.questions, widget.questions)) {
      _index = 0;
      _chars = 0;
      _deleting = false;
      _held = 0;
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    if (widget.questions.isEmpty) return;
    if (!homeCardMotionEnabled(context, ref)) {
      // 关闭动态效果：静态展示第一句完整文案。
      _index = 0;
      _deleting = false;
      _held = 0;
      _chars = _current.length;
      return;
    }
    _timer = Timer.periodic(_tick, (_) => _advance());
  }

  void _advance() {
    if (!mounted || widget.questions.isEmpty) return;
    if (!homeCardMotionEnabled(context, ref)) return;
    setState(() {
      if (_deleting) {
        if (_chars > 0) {
          _chars -= 1;
          return;
        }
        _deleting = false;
        _index = (_index + 1) % widget.questions.length;
        return;
      }
      if (_chars < _current.length) {
        _chars += 1;
        return;
      }
      _held += 1;
      if (_held >= _holdTicks) {
        _held = 0;
        _deleting = true;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final text = _current;
    final shown = _chars >= text.length ? text : text.substring(0, _chars);
    return Container(
      key: ValueKey('home-feature-ask-field-${widget.id}'),
      height: _askFieldHeight,
      padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
      decoration: BoxDecoration(
        color: PetColors.homeEntryAskFieldSurface,
        border: Border.all(color: PetColors.homeEntryAskFieldBorder),
        borderRadius: BorderRadius.circular(PetRadius.control),
      ),
      child: Row(
        children: [
          const ComicIcon(
            LucideIcons.sparkles,
            size: 18,
            color: PetColors.homeEntryAskDeep,
          ),
          const SizedBox(width: 8),
          // 光标是「跟着文字走的实心竖线」：与文字同一行、左对齐紧贴末字，
          // 不做闪烁（避免首页持续闪动），也不占输入框右侧固定位置。
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      shown,
                      key: ValueKey('home-feature-ask-typing-${widget.id}'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      textScaler: PetType.fixedTextScaler,
                      style: _askTypingStyle,
                    ),
                  ),
                  if (!reduceMotion) const Text('|', style: _askCaretStyle),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _AskSendButton(
            key: ValueKey('home-feature-ask-send-${widget.id}'),
            onTap: () => widget.onAsk(shown.isEmpty ? null : shown),
            messages: ref.watch(homeMessagesProvider),
          ),
        ],
      ),
    );
  }
}

/// 右侧发送按钮：**主行动档**的扁平圆角方块（品牌珊瑚渐变 + 白色箭头）。
class _AskSendButton extends StatelessWidget {
  const _AskSendButton({
    required this.onTap,
    required this.messages,
    super.key,
  });

  final VoidCallback onTap;

  /// 首页文案目录（语言注入）。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _askSendSize,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: messages.askSendSemantic,
        borderRadius: PetRadius.sm,
        // 3D 底座在面片之外，裁掉就没影了。
        clip: false,
        child: const PetAccentCapsuleFace(
          // 2026-10-28 用户口径（逐字）：「怎么问答的箭头不方呢」——它也要方：
          // 34dp 的小键上取 **`PetRadius.sm`（12）**，比大按钮的 14 再紧一档。
          height: _askSendSize,
          radius: PetRadius.sm,
          depth: 3,
          contentPadding: EdgeInsets.zero,
          // 34dp 的小方块贴在输入框里，不挂主行动那层柔影（会从输入框下沿溢出去）。
          shadowed: false,
          child: Center(
            child: ComicIcon(
              LucideIcons.arrowRight,
              size: 18,
              color: PetColors.onCoral,
            ),
          ),
        ),
      ),
    );
  }
}

/// 输入框下方的建议问题小胶囊：点击带着该问题进问答页。
class _AskSuggestionChips extends StatelessWidget {
  const _AskSuggestionChips({
    required this.id,
    required this.suggestions,
    required this.onAsk,
  });

  final String id;
  final List<String> suggestions;
  final ValueChanged<String?> onAsk;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < suggestions.length; i++) ...[
          if (i > 0) const SizedBox(width: PetSpacing.s2),
          Flexible(
            child: PetPressable(
              key: ValueKey('home-feature-ask-chip-$id-$i'),
              onTap: () => onAsk(suggestions[i]),
              semanticLabel: suggestions[i],
              borderRadius: PetRadius.round,
              child: Container(
                height: _askChipHeight,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  // 用户口径 2026-10-20（方案 A「本卡专用半透明白」）：桃色（暖橙）压在这张
                  // 冷调浅青白卡面上色相跨了、成了整卡最跳的一块（「气泡颜色太突出了，
                  // 一定要适配入口卡片」）。回到本卡既有的 `homeEntryAskChipSurface`
                  // （白 60%）—— 与输入框（白 72%）同族、比它淡一档，不再外挂暖色。
                  color: PetColors.homeEntryAskChipSurface,
                  borderRadius: BorderRadius.circular(PetRadius.round),
                ),
                child: Text(
                  suggestions[i],
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: _askChipStyle,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
