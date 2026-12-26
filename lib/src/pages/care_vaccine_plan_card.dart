import 'package:flutter/material.dart';

import '../care/care_knowledge.dart';
import '../pet_vaccine/pet_vaccine_messages.dart';
import '../pet_vaccine/pet_vaccine_models.dart';
import '../pet_vaccine/pet_vaccine_records_notifier.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import 'care_common.dart';

import '../theme/pet_typography.dart';

/// 「要打的疫苗」清单卡（护理笔记 · 疫苗）。
///
/// 用户口径 2026-10-28：疫苗页要按宠物的品种把该接种的疫苗列出来，并让用户勾掉
/// 已经打过的。卡面只做三件事：
///
/// - 卡头说清单从哪来（`按布偶猫列了 3 针`）与已记录进度（`已记录 1/3`）；
/// - 每一行是一支疫苗：必打 / 建议 / 可选 + 预防什么 + 打没打过（最近一次的日期）；
/// - 卡底一句免责：清单按常见程序整理，具体以说明书与医生意见为准。
///
/// 点一行进这一支的单独页面（`CareVaccineDetailPage`）；这一页不自己写记录。
class CareVaccinePlanCard extends StatelessWidget {
  const CareVaccinePlanCard({
    required this.plan,
    required this.messages,
    required this.records,
    required this.onTapEntry,
    required this.onRetry,
    super.key,
  });

  final PetVaccinePlan plan;
  final PetVaccineMessages messages;
  final PetVaccineRecordsState records;
  final ValueChanged<PetVaccineEntry> onTapEntry;

  /// 疫苗本读取失败时的重试入口。
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final recorded = records.recordedCountOf(plan.keys);
    final total = plan.entries.length;
    final hint = plan.speciesKnown
        ? messages.planHint(total)
        : messages.unknownSpeciesHint;
    // 物种不明时没有「成年猫 / 成年犬」这一档，年龄行整行不占位。
    final stage = plan.speciesKnown
        ? messages.stageLabel(isCat: plan.isCat, ageMonths: plan.ageMonths)
        : '';
    final breedNote = _firstBreedNote();
    return CareSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Text(
                  hint,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: _PlanType.title,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              CareStatePill(
                label: messages.progressRecorded(recorded, total),
                tone: recorded > 0 ? CareStateTone.info : CareStateTone.mute,
                fontSize: _PlanType.caption,
                height: 20,
              ),
            ],
          ),
          if (stage.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              stage,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: _PlanType.label,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
          if (records.phase == PetVaccinePhase.error) ...[
            const SizedBox(height: PetSpacing.s1),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    messages.recordsError,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.danger,
                      fontSize: _PlanType.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: PetColors.careNoteInk,
                    minimumSize: const Size(0, PetSizes.touchTarget),
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s2,
                    ),
                  ),
                  child: Text(
                    messages.retry,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      fontSize: _PlanType.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          const CareDashedDivider(),
          for (var index = 0; index < plan.entries.length; index++) ...[
            if (index > 0) const CareDashedDivider(),
            _VaccineRow(
              entry: plan.entries[index],
              messages: messages,
              latest: records.latestFor(plan.entries[index].key),
              onTap: () => onTapEntry(plan.entries[index]),
            ),
          ],
          if (breedNote != null) ...[
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '${messages.breedNoteLabel}  ',
                    style: const TextStyle(
                      color: PetColors.careNoteInk,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  TextSpan(text: breedNote),
                ],
              ),
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: _PlanType.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            messages.disclaimer,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: _PlanType.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }

  /// 卡面只放**第一条**品种提示（短鼻犬可能同时命中核心与窝咳两条）：
  /// 完整的一针一条留在记录弹层里，卡上不堆长文。
  String? _firstBreedNote() {
    for (final entry in plan.entries) {
      if (entry.hasBreedNote) return entry.breedNote;
    }
    return null;
  }
}

/// 清单里的一行：状态点 + 名称 + 建议档 + 预防 + 记录状态 + 箭头。
class _VaccineRow extends StatelessWidget {
  const _VaccineRow({
    required this.entry,
    required this.messages,
    required this.latest,
    required this.onTap,
  });

  final PetVaccineEntry entry;
  final PetVaccineMessages messages;
  final PetVaccineRecord? latest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final record = latest;
    final requirement = messages.requirementLabel(entry.requirement);
    final recordedLine = record == null
        ? null
        : messages.recordedLine(record.givenAtLocal);
    // 没记录过的行直接把「点一下记上」写出来（用户口径 2026-10-29：小学生都看得懂）；
    // 读屏仍读「还没记录」，不把操作提示当成状态念。
    final status = recordedLine ?? messages.notRecordedHint;
    return PetPressable(
      borderRadius: PetRadius.sm,
      semanticLabel:
          '${entry.name}，$requirement，'
          '${recordedLine ?? messages.notRecordedLine}',
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // 2026-10-30 用户口径（附「针-药.png」）：「每个疫苗前面现在是一个圆圈
            // 按钮，改为这个」——行首那枚 20dp 记录状态圆点换成 3D 针药贴纸；打过
            // 与否仍由下一行的状态文案表达（绿勾不再作为状态标记）。
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: PetStickerIcon(PetAssets.careVaccineDoseIcon, size: 28),
            ),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: _PlanType.title,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      CareStatePill(
                        label: requirement,
                        tone: careToneOfVaccineRequirement(entry.requirement),
                        fontSize: PetTextSize.micro,
                        height: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    entry.prevents,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: _PlanType.label,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: record == null
                          ? PetColors.textTertiary
                          : PetColors.success,
                      fontSize: _PlanType.caption,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PetSpacing.s1),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: PetChevron(height: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// 建议档 → 状态胶囊色调：必打走红色、建议走绿色、可选走中性。
///
/// 用户口径 2026-10-29：「只有疫苗的必打做成红色」——必打从原来的暖橙 [CareStateTone.warn]
/// 提到 [CareStateTone.danger]，与页面其它去红后的深绿知识块分开；建议 / 可选不动。
/// 清单卡与记录弹层共用这一个映射，两处不会一处红一处绿。
CareStateTone careToneOfVaccineRequirement(PetVaccineRequirement requirement) =>
    switch (requirement) {
      PetVaccineRequirement.core => CareStateTone.danger,
      PetVaccineRequirement.recommended => CareStateTone.info,
      PetVaccineRequirement.optional => CareStateTone.mute,
    };

/// 本卡的三个字号档。
///
/// 与护理笔记页的 `_NoteType` 同一份派生（视觉上两处必须是同一档），但那一份是页面
/// 私有常量，这里按同一角色从全局 token 再派生一次，值不写裸数字（AGENTS §51）。
abstract final class _PlanType {
  /// 疫苗名 / 卡头那行。
  static const double title = PetType.bodyLarge;

  /// 次要说明（预防哪些病、品种提示）。
  static const double label = PetType.compactButton;

  /// 脚注 / 状态 / 胶囊。
  static const double caption = PetType.caption;
}
