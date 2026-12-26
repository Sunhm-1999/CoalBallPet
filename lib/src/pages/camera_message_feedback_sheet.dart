// 消息「识别不准?」反馈 / 举报弹层。
//
// 与 xiaohe 的反馈/举报交互对齐：底部弹层选择「反馈 / 举报」，
// 反馈进入输入弹窗；提交走 `CameraAiRepository.submitFeedback`（Mock 后端）。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_ai_repository.dart';
import '../device/camera_preview_sources.dart';
import '../device/device_repository.dart';
import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import 'camera_ai_common.dart';
import 'devices_common.dart';
import 'dart:async';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

/// 弹出「反馈 / 举报」底部弹层。
///
/// [preview] 非空表示「虚拟体验」预览态：提交走注入的 Mock 数据源，
/// 不请求真实接口。[messages] 由调用方按当前语言传入（缺省中文）。
Future<void> showCameraMessageFeedbackSheet(
  BuildContext context, {
  required String messageId,
  CameraPreviewSources? preview,
  CameraMessageCatalog messages = const CameraMessageCatalog.chinese(),
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return AnalyticsPageView(
        pageId: AnalyticsPageId.cameraMessageFeedbackSheet,
        entry: 'dialog',
        child: PetBottomSheetSurface(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SheetRow(
                    label: messages.feedbackLabel,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _showFeedbackInput(
                        context,
                        messageId: messageId,
                        preview: preview,
                        messages: messages,
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  _SheetRow(
                    label: messages.reportLabel,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        _submitTipOff(
                          context,
                          messageId: messageId,
                          preview: preview,
                          messages: messages,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: 14,
      color: const Color(0xFFF5F8FC),
      pressedColor: const Color(0xFFF0E5DC),
      child: SizedBox(
        height: 52,
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.bodyLarge,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

void _showFeedbackInput(
  BuildContext context, {
  required String messageId,
  CameraPreviewSources? preview,
  CameraMessageCatalog messages = const CameraMessageCatalog.chinese(),
}) {
  final controller = TextEditingController();
  unawaited(
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x450F172A),
      builder: (dialogContext) {
        Future<void> submit() async {
          final content = controller.text.trim();
          if (content.isEmpty) {
            cameraAiToast(dialogContext, messages.feedbackEmptyHint);
            return;
          }
          final repository =
              preview?.ai ??
              ProviderScope.containerOf(
                dialogContext,
                listen: false,
              ).read(cameraAiRepositoryProvider) ??
              MockCameraAiRepository(language: messages.language);
          final result = await repository.submitFeedback(
            messageId: messageId,
            type: AiMessageFeedbackType.feedback,
            content: content,
          );
          if (!dialogContext.mounted) return;
          Navigator.of(dialogContext).pop();
          switch (result) {
            case DeviceSucceeded<void>():
              cameraAiToast(context, messages.feedbackSucceededHint);
            case DeviceFailed<void>():
              cameraAiToast(
                context,
                messages.feedbackFailedHint,
                isError: true,
              );
          }
        }

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 40),
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  messages.feedbackInputTitle,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  maxLines: 3,
                  maxLength: 100,
                  decoration: InputDecoration(
                    hintText: messages.feedbackInputHint,
                    filled: true,
                    fillColor: const Color(0xFFF5F8FC),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DeviceTapTarget(
                        onTap: () => Navigator.of(dialogContext).pop(),
                        semanticLabel: messages.cancelLabel,
                        borderRadius: 20,
                        color: const Color(0xFFF5F2EF),
                        pressedColor: const Color(0xFFEFE7E0),
                        child: SizedBox(
                          height: 42,
                          child: Center(
                            child: Text(
                              messages.cancelLabel,
                              textScaler: deviceTextScaler,
                              style: const TextStyle(
                                color: PetColors.textSecondary,
                                fontSize: PetTextSize.body,
                                fontWeight: PetTextWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CameraAiPrimaryButton(
                        label: messages.confirmLabel,
                        height: 42,
                        onTap: submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(controller.dispose),
  );
}

Future<void> _submitTipOff(
  BuildContext context, {
  required String messageId,
  CameraPreviewSources? preview,
  CameraMessageCatalog messages = const CameraMessageCatalog.chinese(),
}) async {
  final repository =
      preview?.ai ??
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(cameraAiRepositoryProvider) ??
      MockCameraAiRepository(language: messages.language);
  final result = await repository.submitFeedback(
    messageId: messageId,
    type: AiMessageFeedbackType.tipOff,
    content: '',
  );
  if (!context.mounted) return;
  switch (result) {
    case DeviceSucceeded<void>():
      cameraAiToast(context, messages.reportSucceededHint);
    case DeviceFailed<void>():
      cameraAiToast(context, messages.reportFailedHint, isError: true);
  }
}
