import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'happy_time_messages.dart';

/// 点击右上角相机后可选择的发布方式。
enum HappyTimeCreateAction { capture, album, device }

Future<HappyTimeCreateAction?> showHappyTimeCreateSheet({
  required BuildContext context,
  required HappyTimeMessageCatalog messages,
}) {
  return showModalBottomSheet<HappyTimeCreateAction>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    builder: (sheetContext) {
      return _HappyTimeCreateSheet(messages: messages);
    },
  );
}

class _HappyTimeCreateSheet extends StatelessWidget {
  const _HappyTimeCreateSheet({required this.messages});

  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PetColors.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(HappyTimeMomentsStyle.sheetTopRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetAction(
              title: messages.captureOptionTitle,
              subtitle: messages.captureOptionSubtitle,
              onTap: () =>
                  Navigator.of(context).pop(HappyTimeCreateAction.capture),
            ),
            const _SheetDivider(),
            _SheetAction(
              title: messages.albumOptionTitle,
              onTap: () =>
                  Navigator.of(context).pop(HappyTimeCreateAction.album),
            ),
            const _SheetDivider(),
            _SheetAction(
              title: messages.deviceOptionTitle,
              onTap: () =>
                  Navigator.of(context).pop(HappyTimeCreateAction.device),
            ),
            const SizedBox(
              height: HappyTimeMomentsStyle.sheetGroupGap,
              child: ColoredBox(color: PetColors.canvas),
            ),
            _SheetAction(
              title: messages.cancelLabel,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetDivider extends StatelessWidget {
  const _SheetDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: HappyTimeMomentsStyle.dividerThickness,
      thickness: HappyTimeMomentsStyle.dividerThickness,
      color: HappyTimeMomentsStyle.dividerColor,
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({required this.title, required this.onTap, this.subtitle});

  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: subtitle == null ? title : '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: HappyTimeMomentsStyle.sheetActionMinHeight,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: PetTypography.section),
                  if (subtitle != null) ...[
                    const SizedBox(height: HappyTimeMomentsStyle.sheetTitleGap),
                    Text(
                      subtitle!,
                      style: PetTypography.label.copyWith(
                        color: PetColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
