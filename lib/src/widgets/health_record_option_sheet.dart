import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/health_record_providers.dart';
import '../health_record/health_record_models.dart';
import '../health_record/health_record_style.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'comic_icon.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

/// 打开「记数据」的四项选择弹层：选中返回 [HealthRecordKind]；点遮罩 / 返回键取消
/// 返回 null。
///
/// 用户口径 2026-11-25：点右侧那枚浮动按钮先弹出四项（记步数 / 记饮食 / 记饮水 /
/// 记睡眠），**不是直接记录**；点某一项再进该项详情页。
Future<HealthRecordKind?> showHealthRecordSheet(BuildContext context) {
  return showModalBottomSheet<HealthRecordKind>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: const AnimationStyle(
      duration: PetMotion.slow,
      reverseDuration: PetMotion.normal,
    ),
    builder: (_) => const _HealthRecordOptionSheet(),
  );
}

/// 弹层内容：居中标题 + 关闭键 + 一排四项。
///
/// 四项用 [`Expanded`] 均分一行：320dp 的最窄屏上每格约 70dp，52dp 的圆形图标底
/// 与 13dp 标签都放得下；不另做「两行两列」的分支。
class _HealthRecordOptionSheet extends ConsumerWidget {
  const _HealthRecordOptionSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(healthRecordMessagesProvider);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      type: MaterialType.transparency,
      child: PetBottomSheetSurface(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            PetSpacing.s5,
            PetSpacing.s4,
            PetSpacing.s5,
            PetSpacing.s5 + safeBottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 标题行：左右各留一枚关闭键的 40dp 槽位，标题在整条中线居中。
              SizedBox(
                height: PetSizes.controlSmall,
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: PetSizes.controlSmall),
                    Expanded(
                      child: Text(
                        messages.entryLabel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    PrototypeDialogCloseButton(
                      semanticLabel: messages.closeSemantic,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: PetSpacing.s5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final kind in HealthRecordKind.values)
                    Expanded(
                      child: _HealthRecordOptionTile(
                        kind: kind,
                        label: messages.kindTitle(kind),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一项：52dp 彩色圆底 + 白色负形图形 + 下方 13dp 标签。
class _HealthRecordOptionTile extends StatelessWidget {
  const _HealthRecordOptionTile({required this.kind, required this.label});

  final HealthRecordKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = healthRecordAccent(kind);
    return PetPressable(
      onTap: () => Navigator.of(context).pop(kind),
      borderRadius: PetRadius.card,
      semanticLabel: label,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: PetSizes.controlLarge,
                height: PetSizes.controlLarge,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: ComicIcon(
                    healthRecordIcon(kind),
                    size: 26,
                    color: PetColors.onCoral,
                  ),
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
