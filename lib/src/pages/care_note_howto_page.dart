import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/care_providers.dart';
import '../care/care_knowledge.dart';
import '../care/care_messages.dart';
import '../care/care_models.dart';
import '../care/care_note_steps.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';

/// 护理笔记的二级页「在家怎么做」：页面标题随护理项取
/// [CareFlowMessages.knowledgeHowFor]（体检 / 疫苗换成「当天 / 接种前后怎么做」）。
///
/// ## 为什么单独一页（2026-11-24）
///
/// 用户口径：「内容还是过多，重点放在记录的时间上，记录是核心，在家怎么做是辅助的
/// 说明，放多级页面去展示文案的东西」。护理笔记首屏因此只剩记录卡 + 一行入口，
/// 原来铺在首屏的全部正文搬到这里：
///
/// * 开头一张引导卡：养宠笔记的 `hook` + 一句话重点 `takeaway` + 建议周期 / 耗时；
/// * 步骤卡（序号 + 一句动作 + 说明 + 一条数字阈值）；
/// * 三行折叠：为什么做 / 别踩坑 · 就医信号 / 需要准备；
/// * 免责声明。
///
/// 内容一条没删、顺序也没变，只是从「首屏铺开」变成「点进来才看」。
///
/// 数据由首屏传入（[knowledge] / [isCat]）：知识表按类目 + 物种取，首屏已经算好，
/// 这里再取一次会和首屏的品种替换结果不一致（`{breed}` 替换在
/// `care_item_plan.dart` 里做）。
class CareNoteHowToPage extends ConsumerWidget {
  const CareNoteHowToPage({
    required this.category,
    required this.knowledge,
    required this.isCat,
    super.key,
  });

  final CareCategory category;

  /// 当前宠物对应的知识（`{breed}` 已替换成品种名）。
  final CareKnowledge knowledge;

  /// 当前宠物是不是猫：步骤阈值与耗时按物种分表。
  final bool isCat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(careFlowMessagesProvider);
    final warnings = careStepWarnings(
      category,
      english: messages.isEnglish,
      isCat: isCat,
    );
    final duration = careDurationLabel(
      category,
      english: messages.isEnglish,
      isCat: isCat,
    );
    final meta = duration == null || duration.isEmpty
        ? knowledge.rule
        : '${knowledge.rule} · $duration';
    return AnalyticsPageView(
      pageId: AnalyticsPageId.careNoteHowto,
      flowId: AnalyticsFlowId.careHome,
      entry: 'push',
      child: CarePageScaffold(
        title: messages.knowledgeHowFor(category),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _HowToIntro(knowledge: knowledge, meta: meta),
            const SizedBox(height: PetSpacing.s3),
            for (var index = 0; index < knowledge.steps.length; index++) ...[
              _CareStepCard(
                index: index + 1,
                step: knowledge.steps[index],
                // 警示表按「护理项 + 物种」给，长度不保证等于步骤数：取不到不画。
                warning: index < warnings.length ? warnings[index] : null,
                messages: messages,
              ),
              if (index != knowledge.steps.length - 1)
                const SizedBox(height: PetSpacing.s2),
            ],
            const SizedBox(height: PetSpacing.s3),
            _CareFolds(messages: messages, knowledge: knowledge),
            const SizedBox(height: PetSpacing.s3),
            Text(
              messages.knowledgeDisclaimer,
              textScaler: PetType.fixedTextScaler,
              style: PetTypography.caption,
            ),
            const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }
}

/// 开头那张引导卡：养宠笔记标题 + 一句话重点 + 建议周期 / 耗时。
///
/// 这三样原先压在护理笔记首屏的配图上（`hook` / `takeaway`）与 meta 行（`rule` +
/// 时长）。首屏只留记录时间之后，它们移到这一页当目录页的开场。
class _HowToIntro extends StatelessWidget {
  const _HowToIntro({required this.knowledge, required this.meta});

  final CareKnowledge knowledge;

  /// `2-3 个月一次，脏了再洗 · 约 35 分钟`。
  final String meta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            knowledge.hook,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.section,
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            knowledge.takeaway,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.body.copyWith(color: PetColors.textSecondary),
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            meta,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.caption.copyWith(
              color: PetColors.textTertiary,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 一张步骤卡：序号 + 一句动作 + 两行说明 + 一条数字阈值。
class _CareStepCard extends StatelessWidget {
  const _CareStepCard({
    required this.index,
    required this.step,
    required this.warning,
    required this.messages,
  });

  final int index;
  final CareKnowledgeStep step;
  final String? warning;
  final CareFlowMessages messages;

  @override
  Widget build(BuildContext context) {
    final warning = this.warning;
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _StepBadge(index: index, label: messages.careStepIndex(index)),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  step.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.section,
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s2),
          Text(
            step.body,
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.body.copyWith(color: PetColors.textSecondary),
          ),
          if (warning != null) ...[
            const SizedBox(height: PetSpacing.s2),
            _CareStepWarning(
              text: warning,
              prefix: messages.careStepWarningPrefix,
            ),
          ],
        ],
      ),
    );
  }
}

/// 步骤序号圆：珊瑚底 + 白字。
class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.index, required this.label});

  final int index;
  final String label;

  /// 序号圆直径。
  static const double _size = 24;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: PetColors.coral,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$index',
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.button.copyWith(color: PetColors.onCoral),
        ),
      ),
    );
  }
}

/// 步骤警示条：一条**数字阈值**，不是免责声明。
///
/// 口径来自调研：成熟产品（wikiHow / PetMD / Preventive Vet）的警告都写在"生效的
/// 那一步"，并且是「出血 10 分钟不止 → 打电话」这种可执行阈值；「如有不适请咨询
/// 兽医」这样的句子没有信息量，重复只会让警示条变成噪音（免责声明在页尾已有一处）。
class _CareStepWarning extends StatelessWidget {
  const _CareStepWarning({required this.text, required this.prefix});

  final String text;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1 + 2,
      ),
      decoration: BoxDecoration(
        color: PetColors.dangerSoft,
        borderRadius: BorderRadius.circular(PetRadius.xs),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '!',
            textScaler: PetType.fixedTextScaler,
            style: PetTypography.label.copyWith(color: PetColors.danger),
          ),
          const SizedBox(width: PetSpacing.s1 + 2),
          Expanded(
            child: Semantics(
              label: '$prefix$text',
              child: Text(
                text,
                textScaler: PetType.fixedTextScaler,
                // 13 / 600：这是要用户真的读进去的一句阈值，不用 12 号常规体。
                style: PetTypography.label.copyWith(color: PetColors.danger),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 三行折叠：为什么做 / 别踩坑 · 就医信号 / 需要准备。
///
/// 这三块原来各占一张白卡、合计约两屏半，是"页面很长"的主要来源；内容一条没删，
/// 只是默认收起——需要的人点开，不需要的人不再被它推着往下滚。
class _CareFolds extends StatelessWidget {
  const _CareFolds({required this.messages, required this.knowledge});

  final CareFlowMessages messages;
  final CareKnowledge knowledge;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Column(
        children: <Widget>[
          _CareFoldRow(
            title: messages.knowledgeWhy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  knowledge.summary,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.bodyLarge,
                ),
                const SizedBox(height: PetSpacing.s2),
                Text(
                  knowledge.why,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.body.copyWith(
                    color: PetColors.textSecondary,
                  ),
                ),
                const SizedBox(height: PetSpacing.s3),
                // 建议周期已经在首屏记录卡出现过一次，这里只放「什么时候该做」，
                // 不再复述第二遍（改版前周期在整页出现 3 次，是"乱"的主要来源之一）。
                Text(
                  knowledge.when,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.caption.copyWith(
                    color: PetColors.careNoteInk,
                  ),
                ),
              ],
            ),
          ),
          const _FoldDivider(),
          _CareFoldRow(
            title: messages.knowledgeTips,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _CareBulletBlock(
                  title: messages.knowledgeMistakes,
                  items: knowledge.avoid,
                ),
                const SizedBox(height: PetSpacing.s3),
                _CareBulletBlock(
                  title: messages.knowledgeVet,
                  items: knowledge.vet,
                ),
              ],
            ),
          ),
          const _FoldDivider(),
          _CareFoldRow(
            title: messages.knowledgeGear,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  knowledge.gear,
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.body,
                ),
                const SizedBox(height: PetSpacing.s2),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(PetSpacing.s2),
                  decoration: BoxDecoration(
                    color: PetColors.taskSkinSurfaceMuted,
                    borderRadius: BorderRadius.circular(PetRadius.xs),
                    border: Border.all(color: PetColors.taskSkinBorder),
                  ),
                  child: Text(
                    knowledge.breed,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.caption.copyWith(
                      color: PetColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoldDivider extends StatelessWidget {
  const _FoldDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      color: PetColors.taskSkinBorder,
    );
  }
}

/// 一行折叠：标题 + 箭头，点开是内容（[AnimatedSize] 展开，不改页面结构）。
class _CareFoldRow extends StatefulWidget {
  const _CareFoldRow({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  State<_CareFoldRow> createState() => _CareFoldRowState();
}

class _CareFoldRowState extends State<_CareFoldRow> {
  bool _open = false;

  /// 折叠行箭头。
  static const double _chevron = 18;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        PetPressable(
          onTap: () => setState(() => _open = !_open),
          borderRadius: PetRadius.control,
          semanticLabel: widget.title,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s3,
              vertical: PetSpacing.s3,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.cardTitle,
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: PetMotion.fast,
                  child: const Icon(
                    LucideIcons.chevronRight,
                    size: _chevron,
                    color: PetColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: PetMotion.normal,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PetSpacing.s3,
                    0,
                    PetSpacing.s3,
                    PetSpacing.s3,
                  ),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// 小标题 + 一组圆点条目（折叠区里的「容易做错 / 出现这些要看医生」）。
class _CareBulletBlock extends StatelessWidget {
  const _CareBulletBlock({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          textScaler: PetType.fixedTextScaler,
          style: PetTypography.label.copyWith(color: PetColors.textSecondary),
        ),
        const SizedBox(height: PetSpacing.s1),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: PetSpacing.s1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '•',
                  textScaler: PetType.fixedTextScaler,
                  style: PetTypography.body.copyWith(
                    color: PetColors.careNoteInk,
                  ),
                ),
                const SizedBox(width: PetSpacing.s1 + 2),
                Expanded(
                  child: Text(
                    item,
                    textScaler: PetType.fixedTextScaler,
                    style: PetTypography.body,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
