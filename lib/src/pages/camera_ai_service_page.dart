// 毛球摄像机「全能 AI」已开通服务页（独立路由页）。
//
// 对应 xiaohe 的 AllRoundAiServiceScreen：已守护天数头卡 + 自定义关注网格
// （增删改/开关）+ 帮助；关注数据走
// `cameraAiFocusStateProvider`（Mock 后端）。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_ai_models.dart';
import '../device/device_repository.dart';
import '../widgets/common_messages.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import 'camera_ai_common.dart';
import 'camera_ai_focus_controller_notifier.dart';
import 'camera_ai_controller_notifier.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class CameraAiServicePage extends ConsumerStatefulWidget {
  const CameraAiServicePage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    this.canManage = true,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;

  /// 分享用户无管理权限，仅展示。
  final bool canManage;

  @override
  ConsumerState<CameraAiServicePage> createState() =>
      _CameraAiServicePageState();
}

class _CameraAiServicePageState extends ConsumerState<CameraAiServicePage> {
  /// 生产链路（设备页进入）不注入预览数据源。
  CameraAiFocusArgs get _focusArgs => (license: widget.license, preview: null);

  CameraAiArgs get _aiArgs => (license: widget.license, preview: null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(cameraAiFocusStateProvider(_focusArgs).notifier).load(),
      );
      unawaited(
        ref.read(cameraAiStateProvider(_aiArgs).notifier).loadDeviceState(),
      );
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
                    messages.aiServiceTitle,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.section,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    messages.aiServiceHelpBody,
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
        .read(cameraAiFocusStateProvider(_focusArgs).notifier)
        .add(title: values.title, content: values.content);
    if (failure != null && mounted) {
      cameraAiToast(context, _focusFailureMessage(failure), isError: true);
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
        .read(cameraAiFocusStateProvider(_focusArgs).notifier)
        .edit(id: item.id, title: values.title, content: values.content);
    if (failure != null && mounted) {
      cameraAiToast(context, _focusFailureMessage(failure), isError: true);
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
        .read(cameraAiFocusStateProvider(_focusArgs).notifier)
        .delete(id: item.id);
    if (failure != null && mounted) {
      cameraAiToast(context, _focusFailureMessage(failure), isError: true);
    }
  }

  Future<void> _toggleFocus(AiCustomFocusItem item, bool enabled) async {
    final failure = await ref
        .read(cameraAiFocusStateProvider(_focusArgs).notifier)
        .toggle(id: item.id, enabled: enabled);
    if (failure != null && mounted) {
      cameraAiToast(context, _focusFailureMessage(failure), isError: true);
    }
  }

  String _focusFailureMessage(Object failure) {
    // 关注名称命中内容安全词表（服务端 400 `AI_FOCUS_NAME_SENSITIVE`）：与本地预检
    // 同一句。正常路径本地已经拦住，这一条只在旧包 / 词库未覆盖时兜底。
    if (failure is DeviceFailure &&
        failure.serverCode == 'AI_FOCUS_NAME_SENSITIVE') {
      return ref.read(cameraMessagesProvider).focusNameSensitive;
    }
    return ref.read(cameraMessagesProvider).actionFailedHint;
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final focusState = ref.watch(cameraAiFocusStateProvider(_focusArgs));
    final deviceState = ref.watch(
      cameraAiStateProvider(_aiArgs).select((s) => s.deviceState),
    );
    final openDay = deviceState?.openDay ?? 0;
    return CameraAiPageScaffold(
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.aiServiceTitle,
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
            child: focusState.loading && focusState.config == null
                ? CameraAiLoading(copy: messages.serviceInfoLoadingLabel)
                : PrototypePullToRefresh(
                    keyPrefix: 'camera-ai-service-pull-refresh',
                    messages: CommonMessageCatalog(messages.language),
                    onRefresh: () async {
                      await ref
                          .read(cameraAiFocusStateProvider(_focusArgs).notifier)
                          .load();
                      await ref
                          .read(cameraAiStateProvider(_aiArgs).notifier)
                          .refreshDeviceState();
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                      children: [
                        _PackageHeader(openDay: openDay, messages: messages),
                        // 分享用户只读：不展示自定义关注网格，
                        // 仅展示“请联系属主用户 / 分享用户暂无设置权限”提示。
                        if (!widget.canManage)
                          CameraAiReadonlyNotice(messages: messages)
                        else ...[
                          const SizedBox(height: 20),
                          CameraAiFocusGrid(
                            items: focusState.items,
                            saving: focusState.saving,
                            onAdd: _addFocus,
                            onEdit: _editFocus,
                            onDelete: _deleteFocus,
                            onSwitch: _toggleFocus,
                            messages: messages,
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PackageHeader extends StatelessWidget {
  const _PackageHeader({required this.openDay, required this.messages});

  final int openDay;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF2F8FF), Color(0xFFF6FAFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBDDAFC)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 74,
            height: 64,
            child: MaoqiuButlerOrb(size: 64),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      messages.allRoundAiShortLabel,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        messages.activatedLabel,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: PetTextSize.micro,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  messages.aiGuardDaysLabel(openDay),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.bold,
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
