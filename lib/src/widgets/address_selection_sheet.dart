import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../profile/address_book_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 地址选择弹层的结果：选中某条地址，或点了「新增收货地址」。
///
/// 用结果类型而不是回调：调用方拿到结果时弹层已经关闭，可以直接接着开第二个
/// 弹层（新增表单），不需要在弹层内部再叠弹层。
@immutable
final class AddressSelectionOutcome {
  const AddressSelectionOutcome.selected(this.entry) : createNew = false;

  const AddressSelectionOutcome.createNew() : entry = null, createNew = true;

  /// 选中的地址；[createNew] 为 true 时为 null。
  final AddressBookEntry? entry;

  /// 用户点的是「新增收货地址」。
  final bool createNew;
}

/// 收货地址选择弹层（通用）：从地址簿里挑一个地址，用户取消时返回 null。
///
/// 收敛背景（`AGENTS.md` §56/§57）：「宠物动作学习 → 电子奖状领取」与
/// 「萌宠擂台 → 获奖收货信息」两处都需要「从地址簿挑一个地址」这一步，
/// 弹层骨架（标题 + 单选地址行 + 点行返回）、选中态图标、返回类型与文案层级
/// 完全一致，只差一个标题，因此收敛成这一个实现；后续新增第三处直接调用，
/// 不再各写一份。
///
/// [allowCreateNew] 打开时在列表底部追加一行「＋ 新增收货地址」，用于调用方
/// 自己接得住「新建」流程的页面（赛事收货页）；只在已有地址里挑的调用方
/// （电子奖状领取）保持默认 false，行为与收敛前完全一致。
///
/// 文案由调用方按自己的 `XxxMessageCatalog` 传入，本组件不拼业务文案。
Future<AddressSelectionOutcome?> showAddressSelectionSheet(
  BuildContext context, {
  required String title,
  required List<AddressBookEntry> entries,
  String? selectedId,
  bool allowCreateNew = false,
  String createNewLabel = '＋ 新增收货地址',
}) {
  return showModalBottomSheet<AddressSelectionOutcome>(
    context: context,
    backgroundColor: PetColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(PetRadius.feature),
      ),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PetSizes.pageGutter,
          PetSpacing.s4,
          PetSizes.pageGutter,
          PetSpacing.s6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            for (final entry in entries)
              Builder(
                builder: (context) {
                  final selected =
                      entry.id == selectedId ||
                      (selectedId == null && entry.isDefault);
                  return DecoratedBox(
                    key: ValueKey('address-selection-${entry.id}'),
                    decoration: BoxDecoration(
                      // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
                      // 行首原有单选圆保留，文字不变。
                      color: selected
                          ? PetListSelectStyle.face
                          : Colors.transparent,
                      border: selected ? PetListSelectStyle.border : null,
                      borderRadius: BorderRadius.circular(PetRadius.sm),
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ComicIcon(
                        selected ? LucideIcons.circleDot : LucideIcons.circle,
                        color: PetColors.coral,
                      ),
                      title: Text(
                        '${entry.name}  ${entry.phone}',
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.label,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      subtitle: Text(
                        entry.fullAddress,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.caption,
                        ),
                      ),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(AddressSelectionOutcome.selected(entry)),
                    ),
                  );
                },
              ),
            if (allowCreateNew) ...[
              if (entries.isNotEmpty)
                const Divider(
                  height: PetSpacing.s5,
                  color: PetColors.surfaceBorder,
                ),
              ListTile(
                key: const ValueKey('address-selection-create'),
                contentPadding: EdgeInsets.zero,
                leading: const ComicIcon(
                  LucideIcons.circlePlus,
                  color: PetColors.coral,
                ),
                title: Text(
                  createNewLabel,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.coral,
                    fontSize: PetTextSize.label,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                onTap: () => Navigator.of(
                  context,
                ).pop(const AddressSelectionOutcome.createNew()),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
