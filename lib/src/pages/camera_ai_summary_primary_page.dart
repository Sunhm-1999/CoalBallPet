// 毛球摄像机「AI 总结报告 - 关键事件」页（独立路由页）。
//
// 结构对齐 xiaohe 的 AiSummaryPrimaryMessagesScreen：顶部展示重点关注条目描述卡，
// 下方展示该段落关联的关键事件列表，点击进入消息详情。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camera/camera_messages.dart';
import '../device/camera_message_upgrade_config.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import 'camera_ai_common.dart';
import 'camera_ai_summary_controller_notifier.dart';
import 'camera_ai_upgrade_page.dart';
import 'camera_message_detail_page.dart';
import 'devices_common.dart';
import 'dart:async';

import '../theme/pet_typography.dart';

class CameraAiSummaryPrimaryPage extends ConsumerWidget {
  const CameraAiSummaryPrimaryPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.hasAi,
    required this.summaryId,
    required this.paragraph,
    required this.title,
    required this.content,
    required this.lockedStyle,
    this.preview,
    this.cloudPlaybackActive = false,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;
  final bool hasAi;
  final String summaryId;
  final String paragraph;
  final String title;
  final String content;
  final bool lockedStyle;

  /// 「虚拟体验」预览数据源：关键事件列表与消息详情走它，不请求真实接口。
  final CameraPreviewSources? preview;

  /// 设备云回看开通态（进入本页时由消息页带下来）；仅预览态使用，
  /// 生产态仍按套餐台账实时解析。
  final bool cloudPlaybackActive;

  /// 文案目录：由调用方按当前语言传入（缺省中文，与既有口径一致）。
  final CameraMessageCatalog messages;

  AiPrimaryMessagesArgs get _args => (
    license: license,
    summaryId: summaryId,
    paragraph: paragraph,
    preview: preview,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final future = ref.watch(cameraAiPrimaryMessagesProvider(_args));
    return CameraAiPageScaffold(
      // 未开通时底部挂着贴底的「升级开通」条，底部安全区交由它自己补。
      bodyOwnsBottomInset: lockedStyle,
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.keyEventsTitle,
            backLabel: messages.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          // 顶部重点关注条目描述卡（对齐 xiaohe 关键消息页的信息卡结构）。
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFFD9C9)),
            ),
            child: Text(
              content.isEmpty ? title : content,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: PetTextSize.label,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: future.when(
              loading: () => CameraAiLoading(copy: messages.eventsLoadingLabel),
              error: (error, stackTrace) => CameraAiErrorBlock(
                message: messages.eventsLoadFailedHint,
                retryLabel: messages.reloadLabel,
                onRetry: () =>
                    ref.invalidate(cameraAiPrimaryMessagesProvider(_args)),
              ),
              data: (events) {
                if (events.isEmpty) {
                  return CameraAiEmpty(
                    title: messages.noKeyEventsTitle,
                    message: messages.noKeyEventsMessage,
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
                  children: [
                    for (final event in events)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CameraAiMessageTile(
                          event: event,
                          messages: messages,
                          onTap: () => _openDetail(context, ref, event),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (lockedStyle)
            CameraAiLockedUpgradeBar(
              messages: messages,
              onTap: () {
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CameraAiUpgradePage(
                        license: license,
                        deviceId: deviceId,
                        deviceName: deviceName,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openDetail(
    BuildContext context,
    WidgetRef ref,
    AiMessageEvent event,
  ) async {
    // 「虚拟体验」预览态没有真实设备权益：用页面带下来的云回看开通态，
    // 不查生产套餐台账。
    final hasCloud = preview != null
        ? cloudPlaybackActive
        : await resolveDeviceCloudPlayback(
            ref,
            license: license,
            fallback: false,
          );
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CameraMessageDetailPage(
          event: event,
          license: license,
          deviceId: deviceId,
          deviceName: deviceName,
          hasCloudPlayback: hasCloud,
          hasAi: hasAi,
          preview: preview,
        ),
      ),
    );
  }
}
