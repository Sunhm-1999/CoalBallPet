// 毛球摄像机「自定义关注」管理页（已开通全能 AI 时）。
//
// 对应 xiaohe 的 AllRoundAiCustomFocusScreen：关注网格（新增/编辑/删除/开关）+
// 长按拖动排序；数据走
// `cameraAiFocusStateProvider`（Mock 后端）。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import 'camera_ai_common.dart';
import 'camera_ai_focus_controller_notifier.dart';
import 'devices_common.dart';
import '../widgets/common_messages.dart';
import '../widgets/prototype_pull_to_refresh.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class CameraAiFocusPage extends ConsumerStatefulWidget {
  const CameraAiFocusPage({
    required this.license,
    this.canManage = true,
    this.preview,
    super.key,
  });

  final String license;
  final bool canManage;

  /// 「虚拟体验」预览数据源：关注配置的读取与保存走它，不请求真实接口。
  final CameraPreviewSources? preview;

  @override
  ConsumerState<CameraAiFocusPage> createState() => _CameraAiFocusPageState();
}

class _CameraAiFocusPageState extends ConsumerState<CameraAiFocusPage> {
  /// 关注状态 provider 参数：同页多处读取共享同一实例。
  CameraAiFocusArgs get _args =>
      (license: widget.license, preview: widget.preview);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(cameraAiFocusStateProvider(_args).notifier).load());
    });
  }

  void _showHelp() {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFFFFFFFF),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.customFocusTitle,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    messages.focusHelpBody,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CameraAiPrimaryButton(
                    label: messages.gotItLabel,
                    height: 42,
                    onTap: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addFocus() async {
    final messages = ref.read(cameraMessagesProvider);
    final values = await showDialog<({String title, String content})>(
      context: context,
      builder: (_) => CameraAiFocusEditorDialog(messages: messages),
    );
    if (values == null || !mounted) return;
    final failure = await ref
        .read(cameraAiFocusStateProvider(_args).notifier)
        .add(title: values.title, content: values.content);
    if (failure != null && mounted) {
      cameraAiToast(context, messages.saveFailedHint, isError: true);
    }
  }

  Future<void> _editFocus(AiCustomFocusItem item) async {
    final messages = ref.read(cameraMessagesProvider);
    final values = await showDialog<({String title, String content})>(
      context: context,
      builder: (_) => CameraAiFocusEditorDialog(item: item, messages: messages),
    );
    if (values == null || !mounted) return;
    final failure = await ref
        .read(cameraAiFocusStateProvider(_args).notifier)
        .edit(id: item.id, title: values.title, content: values.content);
    if (failure != null && mounted) {
      cameraAiToast(context, messages.saveFailedHint, isError: true);
    }
  }

  Future<void> _deleteFocus(AiCustomFocusItem item) async {
    final messages = ref.read(cameraMessagesProvider);
    final confirmed = await showCameraAiConfirmDialog(
      context,
      title: messages.deleteFocusConfirmTitle,
      message: messages.deleteFocusConfirmMessage,
      confirmLabel: messages.deleteLabel,
      cancelLabel: messages.cancelLabel,
    );
    if (!confirmed || !mounted) return;
    final failure = await ref
        .read(cameraAiFocusStateProvider(_args).notifier)
        .delete(id: item.id);
    if (failure != null && mounted) {
      cameraAiToast(context, messages.deleteFailedHint, isError: true);
    }
  }

  Future<void> _toggleFocus(AiCustomFocusItem item, bool enabled) async {
    final failure = await ref
        .read(cameraAiFocusStateProvider(_args).notifier)
        .toggle(id: item.id, enabled: enabled);
    if (failure != null && mounted) {
      cameraAiToast(
        context,
        ref.read(cameraMessagesProvider).actionFailedHint,
        isError: true,
      );
    }
  }

  Future<void> _reorder(int fromIndex, int toIndex) async {
    final failure = await ref
        .read(cameraAiFocusStateProvider(_args).notifier)
        .reorder(fromIndex, toIndex);
    if (failure != null && mounted) {
      cameraAiToast(
        context,
        ref.read(cameraMessagesProvider).reorderSaveFailedHint,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final state = ref.watch(cameraAiFocusStateProvider(_args));
    return CameraAiPageScaffold(
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.customFocusTitle,
            backLabel: messages.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
            actions: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _showHelp,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  child: Text(
                    messages.helpLabel,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: state.loading && state.config == null
                ? CameraAiLoading(copy: messages.focusConfigLoadingLabel)
                : PrototypePullToRefresh(
                    keyPrefix: 'camera-ai-focus-pull-refresh',
                    messages: CommonMessageCatalog(messages.language),
                    onRefresh: () => ref
                        .read(cameraAiFocusStateProvider(_args).notifier)
                        .load(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                      children: [
                        if (!widget.canManage)
                          CameraAiReadonlyNotice(messages: messages)
                        else
                          CameraAiFocusGrid(
                            items: state.items,
                            saving: state.saving,
                            onAdd: _addFocus,
                            onEdit: _editFocus,
                            onDelete: _deleteFocus,
                            onSwitch: _toggleFocus,
                            onReorder: _reorder,
                            messages: messages,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
