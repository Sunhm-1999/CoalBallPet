import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../pet_guide/pet_guide_messages.dart';
import '../pet_guide/pet_guide_models.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 新手指南的一张**要点卡**：标题 + 逐条做法（默认全部展开）。
///
/// 2026-10-20 再精简（用户口径：「二级页面……内容太多」「一定不高级、简洁」）：
/// 去掉标题下那句「一句话结论」，也去掉卡底的「依据」小字——一张卡只留
/// 「标题 → 做法清单 → 注意（可选）」。内容数据本身不动，只是不再把同一件事说两遍。
///
/// 上一版的口径仍在：**不折叠**（做法直接列出）、**不显示适用范围胶囊**
/// （专属 / 通用对读者不是决策信息；红牌卡的「要立刻就医」保留）。
///
/// 2026-10-20 用户口径：「环境准备这些页面，需要去掉什么什么宠物的专属那一段文案」——
/// 卡头上方那行「金毛巡回犬专属」的 eyebrow 不再渲染：读者是从入口页按品种进来的，
/// 每张卡再报一次品种既重复又占一行；`card.eyebrow` 字段保留在数据模型里。
class PetGuideCardTile extends StatelessWidget {
  const PetGuideCardTile({
    required this.card,
    required this.messages,
    required this.stepIndex,
    required this.accent,
    this.embedded = false,
    super.key,
  });

  /// 卡面数据（纯数据，见 `pet_guide_models.dart`）。
  final PetGuideCard card;

  /// 文案目录（语言注入）。
  final PetGuideMessageCatalog messages;

  /// 这一张在本章里的序号（1 起）：渲染成标题左侧的序号节点。
  final int stepIndex;

  /// 章节配色：节点用它的深端。
  final PetGuideAccent accent;

  /// 步骤节点几何：相对卡片左缘的 x、直径。
  ///
  /// 卡与卡之间的连接线也用同一个 x（见章节页的 `_StepRailLink`）。
  static const double stepNodeLeft = 20;
  static const double stepNodeSize = 28;

  /// 正文左内距：节点右侧 10dp（20 + 28 + 10）。
  static const double _contentLeft = stepNodeLeft + stepNodeSize + 10;

  /// 是否**嵌在章节页那张大卡里**（2026-10-27 用户口径：「环境准备这类的页面，下面应该是
  /// 一个整的白色卡片，只不过每个带序号的段落要空一行」）。
  ///
  /// 为 true 时不画自己的白底 / 描边 / 圆角 / 落影，只渲染「序号节点 + 内容」，
  /// 由章节页把它们收进一张整白卡，条与条之间留一行空隙（`PetGuideStyle.cardGap`）；
  /// 红牌（`card.alert`）仍保留一层淡红内嵌底，警示不丢。
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    // 嵌入模式下每条自己收紧上下内距：大卡外层已有留白，条与条之间靠章节页的空行分隔。
    final verticalPadding = embedded ? PetSpacing.s4 : PetSpacing.s5;
    final content = Stack(
      children: [
        // 序号节点：贴在卡片内标题左侧，与标题首行同高。
        Positioned(
          left: stepNodeLeft,
          top: 16,
          child: _StepNode(index: stepIndex, color: accent.end),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            _contentLeft,
            verticalPadding,
            PetSpacing.s5,
            verticalPadding,
          ),
          child: _buildBody(),
        ),
      ],
    );
    if (embedded) {
      // 2026-11-25 用户口径（逐字）：「为啥新手指南页面的健康管理最下面的要立刻就医
      // 模块是红色的，不要」——红线卡不再套淡红底与红描边，与同章其它卡完全一样。
      return content;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetGuideStyle.cardRadius),
        // 同一轮口径：红线卡的描边也回到普通卡面那圈发丝边，不再用危险色。
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: content,
    );
  }

  Widget _buildBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 2026-11-25 用户口径（逐字）：「也要删除那个要立刻就医的红色标签」——
        // 卡头那枚红色「要立刻就医」标签整块下线（标题仍在，内容不变）。
        Text(
          card.title,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.body,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
        if (card.points.isNotEmpty) ...[
          // 用户口径 2026-10-20：「环境准备这种页面的卡片里面的有横线，都去掉」——
          // 标题与要点之间不再画分隔线，靠间距分层（卡片自己的边框仍在）。
          const SizedBox(height: PetSpacing.s3),
          for (var index = 0; index < card.points.length; index++) ...[
            if (index > 0) const SizedBox(height: PetGuideStyle.bulletGap),
            _Point(text: card.points[index], color: accent.end),
          ],
        ],
        if (card.tip case final tip?) ...[
          const SizedBox(height: PetSpacing.s3),
          _Tip(text: tip),
        ],
      ],
    );
  }
}

/// 步骤节点：章节色实心圆 + 白色序号，外圈一圈卡面色让节点从卡面上浮起来。
class _StepNode extends StatelessWidget {
  const _StepNode({required this.index, required this.color});

  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: PetGuideCardTile.stepNodeSize,
      height: PetGuideCardTile.stepNodeSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: PetColors.surface, width: 2),
      ),
      child: Text(
        '$index',
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.caption,
          height: PetTextHeight.fixed,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 一条做法：文字与卡内标题同一列左对齐，行首用一枚**极浅的章节色圆点**做项目符号。
///
/// 用户口径 2026-10-20：短横线「好像不太行」→ 选定「极浅章节色圆点」：3dp、章节色
/// 30% 透明度，与左侧步骤节点同色系但很淡——有行首指引，又不产生第二条抢眼的圆点语言。
///
/// 圆点**悬挂**在文字左侧（`Positioned(left: -12)`），文字仍与标题左对齐，不会偏右。
class _Point extends StatelessWidget {
  const _Point({required this.text, required this.color});

  final String text;

  /// 章节色（圆点取它的 30% 透明度）。
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Text(
          text,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.label,
            height: PetTextHeight.body,
          ),
        ),
        // 与首行文字的视觉中线对齐（正文 14 / 行高 1.6）。
        Positioned(
          left: -12,
          top: 10,
          child: Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.30),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

/// 「注意」级提示：暖金左条，不与红色红牌抢读。
class _Tip extends StatelessWidget {
  const _Tip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s3,
        vertical: PetSpacing.s2 + 2,
      ),
      decoration: BoxDecoration(
        color: PetColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(PetRadius.xs),
        border: Border(
          left: BorderSide(
            color: PetColors.warning.withValues(alpha: 0.55),
            width: 3,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ComicIcon(
            LucideIcons.info,
            size: PetType.label,
            color: PetColors.warning,
          ),
          const SizedBox(width: PetSpacing.s2),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption - 1,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
