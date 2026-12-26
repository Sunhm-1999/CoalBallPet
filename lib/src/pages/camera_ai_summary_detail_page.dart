// 毛球摄像机「AI 总结报告」详情页（独立路由页）。
//
// 对应 xiaohe 的 AiSummaryReportDetailScreen：今日重点关注（可点进关键事件
// 列表）+ 总结报告正文（diary）；未开通时 lockedStyle 底部带升级按钮。
// 该页同时是「更多报告」Tab 里历史报告的查看页，与「今日总结」Tab 布局一致。
//
// 语言注入：本页保持无 Provider 依赖的 StatelessWidget（测试/预览可直接构造，
// 不必包 ProviderScope），文案目录由调用方传入；缺省为中文，与既有口径一致。

import 'package:flutter/material.dart';

import '../camera/camera_messages.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import 'camera_ai_common.dart';
import 'camera_ai_summary_primary_page.dart';
import 'camera_ai_upgrade_page.dart';
import 'devices_common.dart';
import 'dart:async';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class CameraAiSummaryDetailPage extends StatelessWidget {
  const CameraAiSummaryDetailPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.hasAi,
    required this.summary,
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
  final AiDailySummary summary;
  final bool lockedStyle;

  /// 「虚拟体验」预览数据源：透传给「关键事件」二级页（不请求真实接口）。
  final CameraPreviewSources? preview;

  /// 设备云回看开通态；仅预览态透传给二级页。
  final bool cloudPlaybackActive;

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return CameraAiPageScaffold(
      // 未开通时底部挂着贴底的「升级开通」条，底部安全区交由它自己补。
      bodyOwnsBottomInset: lockedStyle,
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.aiSummaryReportTitle,
            backLabel: messages.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
              children: [
                CameraAiSectionTitle(title: messages.primaryFocusTitle),
                const SizedBox(height: 10),
                if (summary.primaryList.isEmpty)
                  CameraAiCard(child: Text(messages.noPrimaryFocusLabel))
                else
                  for (final item in summary.primaryList)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CameraAiPrimaryItemCard(
                        item: item,
                        messages: messages,
                        onView: () {
                          unawaited(
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CameraAiSummaryPrimaryPage(
                                  license: license,
                                  deviceId: deviceId,
                                  deviceName: deviceName,
                                  hasAi: hasAi,
                                  summaryId: summary.summaryId,
                                  paragraph: item.paragraph,
                                  title: item.title,
                                  content: item.content,
                                  lockedStyle: lockedStyle,
                                  preview: preview,
                                  cloudPlaybackActive: cloudPlaybackActive,
                                  messages: messages,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                const SizedBox(height: 10),
                CameraAiSectionTitle(title: messages.summaryReportTitle),
                const SizedBox(height: 10),
                CameraAiCard(
                  child: Text(
                    aiSummaryPlainText(summary.diary).isEmpty
                        ? messages.noSummaryContentLabel
                        : aiSummaryPlainText(summary.diary),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF1F2937),
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // 报告正文由 AI 生成，卡片下方居中声明来源（样式与「今日总结」
                // Tab 底部免责声明一致）。
                Text(
                  messages.aiGeneratedNotice,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.caption,
                  ),
                ),
              ],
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
}
