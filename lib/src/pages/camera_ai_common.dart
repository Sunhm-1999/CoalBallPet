// 毛球摄像机「全能 AI」链路共享 UI 组件。
//
// 所有 AI 页面复用这里的头部、卡片、消息卡片、状态块与弹窗，保证
// furball 暖色毛球风格一致；不放业务逻辑。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../camera/camera_messages.dart';
import '../data/content_safety.dart';
import '../device/camera_ai_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/decode_size.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_switch.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 把智能体返回的报告 HTML 片段转换为纯文本（对齐 xiaohe 的 `_plainReportText`）：
/// `<br>` / `</p>` 转换为换行、去掉其余标签，并还原 `&nbsp;` 与 `&amp;`。
/// AI 总结报告正文（diary）由智能体以 HTML 片段返回，直接展示会把 `<br>` 原样显示。
String aiSummaryPlainText(String html) {
  return html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');
}

/// AI 页面统一暖色背景 + 安全区。
///
/// [bodyOwnsBottomInset]：正文自带一条**贴底**的横条时传 true（总结页的「生成报告」
/// 条、本文件那枚共享的「升级开通」条、开通页、关注引导页、虚拟体验监控页都是）。
///
/// 2026-11-19 用户口径（附截图）：「有些界面的底部 bar 组件下面没有贴底，漏出了一条背景」
/// ——此前骨架一律用 `SafeArea(child:)`（`bottom` 默认 true）把整条 body 抬到安全区上沿，
/// 页内那条带底色的吸底条于是停在安全区上沿，下面露出极光底一条（高度 = 安全区）。
/// 现在有贴底条时骨架不再吃底部安全区，整列铺到屏幕最底，由那条横条自己把
/// `MediaQuery.paddingOf(context).bottom` 折进**底色面之内**的内距——与
/// `PetSchoolPageScaffold.bottomBar`、`pet_spine_avatar_generating_page` 同一手法。
class CameraAiPageScaffold extends StatelessWidget {
  const CameraAiPageScaffold({
    required this.child,
    this.bodyOwnsBottomInset = false,
    super.key,
  });

  final Widget child;

  /// 正文是否自己负责补底部安全区（见类注释）。
  final bool bodyOwnsBottomInset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: PetAppBackground()),
          // 有贴底条时底部安全区交给条自己补，否则安全区那一条会露出页面底色。
          SafeArea(bottom: !bodyOwnsBottomInset, child: child),
        ],
      ),
    );
  }
}

/// AI 页面统一顶栏：返回 + 标题 + 可选右侧操作。
///
/// 标题相对屏幕水平居中：返回键与右侧操作各占一端，标题叠在中间，不随右侧
/// 操作数量/宽度偏移（如消息详情页双操作按钮时也能保持居中）。
class CameraAiHeader extends StatelessWidget {
  const CameraAiHeader({
    required this.title,
    required this.onBack,
    this.actions = const <Widget>[],
    this.backLabel = '返回',
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> actions;

  /// 返回键的无障碍文案。
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: PetSizes.pageHeaderHeight,
      child: Padding(
        // 2026-11-12：返回键左缘 / 右上角操作按钮右缘与设备族页头统一为
        // 12dp + 横屏安全区。
        padding: EdgeInsets.only(
          left: 12 + MediaQuery.paddingOf(context).left,
          right: 12 + MediaQuery.paddingOf(context).right,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox.square(
                dimension: 42,
                // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一口径）。
                child: DeviceTapTarget(
                  onTap: onBack,
                  semanticLabel: backLabel,
                  child: const BackArrowIcon(),
                ),
              ),
            ),
            // 标题相对屏幕居中；左右各留 66 避让，防止长标题与返回键/操作重叠。
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 66),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
          ],
        ),
      ),
    );
  }
}

/// 暖色 toast（与设备页风格一致）。
void cameraAiToast(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  showFurballToast(
    context,
    message: message,
    variant: isError ? FurballToastVariant.error : FurballToastVariant.normal,
  );
}

/// 白色暖色卡片（消息/报告/套餐通用）。
class CameraAiCard extends StatelessWidget {
  const CameraAiCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
    this.color = const Color(0xFFFFFFFF),
    this.borderColor = const Color(0xFFE5E7EB),
    this.onTap,
    this.openLabel = '打开',
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  /// 可点击时的无障碍文案。
  final String openLabel;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: onTap == null ? '' : openLabel,
      color: color,
      pressedColor: const Color(0xFFF3F4F6),
      borderRadius: radius,
      border: Border.all(color: borderColor),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A0F172A),
          offset: Offset(0, 8),
          blurRadius: 20,
        ),
      ],
      child: Padding(padding: padding, child: child),
    );
  }
}

/// 主按钮（扁平主行动面）。
class CameraAiPrimaryButton extends StatelessWidget {
  const CameraAiPrimaryButton({
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.height = 48,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    // 扁平口径（用户 2026-12）：原来是「珊瑚实色 + 按压深珊瑚」的实心块，
    // 现在静止态走品牌珊瑚渐变 `PetFlatButtons.primaryFace`、按压整片换
    // `pressedFace`，并只保留那一层珊瑚柔影；高 48 / 圆角 24 / 字号 16/w800、
    // 禁用态的 `Opacity(0.5)` 分支一行未动。
    return DeviceTapTarget(
      onTap: enabled ? onTap : null,
      semanticLabel: label,
      borderRadius: 24,
      gradient: PetFlatButtons.primaryFace,
      pressedColor: PetFlatButtons.pressedFace,
      boxShadow: PetFlatButtons.primaryShadow,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          height: height,
          alignment: Alignment.center,
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.bodyLarge,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

/// 暖色小胶囊（筛选 chip / 关注标签）。
class CameraAiPill extends StatelessWidget {
  const CameraAiPill({
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    // 扁平口径（用户 2026-12）：选中走「品牌水洗」档（washFace/washInk），
    // 未选走弱行动档（softFace/softInk）。芯片是内容撑开的，加发丝描边会让
    // 外框涨 2dp，故这里只用平色面片——尺寸 / 圆角 16 / 字号一行未动。
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: 16,
      color: selected ? PetFlatButtons.washFace : PetFlatButtons.softFace,
      pressedColor: const Color(0xFFFFE7DC),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 5)],
            Text(
              label,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: selected
                    ? PetFlatButtons.washInk
                    : PetFlatButtons.softInk,
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 加载态。
class CameraAiLoading extends StatelessWidget {
  const CameraAiLoading({this.copy = '加载中…', super.key});

  final String copy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFF1978E4),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            copy,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.label,
            ),
          ),
        ],
      ),
    );
  }
}

/// 错误态 + 重试。
class CameraAiErrorBlock extends StatelessWidget {
  const CameraAiErrorBlock({
    required this.message,
    required this.onRetry,
    this.retryLabel = '重新加载',
    super.key,
  });

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ComicIcon(
              LucideIcons.circleAlert,
              color: PetColors.danger,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 16),
            DevicePrototypePillButton(
              label: retryLabel,
              selected: false,
              onTap: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// 空态。
class CameraAiEmpty extends StatelessWidget {
  const CameraAiEmpty({required this.title, required this.message, super.key});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MaoqiuButlerOrb(size: 112),
            const SizedBox(height: 10),
            Text(
              title,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: PetTextSize.section,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 日期标题（今天 / X年X月X日）。
class CameraAiDateTitle extends StatelessWidget {
  const CameraAiDateTitle({
    required this.date,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final DateTime date;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sameDay =
        now.year == date.year && now.month == date.month && now.day == date.day;
    final label = sameDay ? messages.todayLabel : messages.dateLabel(date);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.bodyLarge,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 小时分组条。
class CameraAiHourLabel extends StatelessWidget {
  const CameraAiHourLabel({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            text,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: ColoredBox(
              color: Color(0xFFE5E7EB),
              child: SizedBox(height: 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// AI 总结报告入口卡片。
class CameraAiSummaryCard extends StatelessWidget {
  const CameraAiSummaryCard({
    required this.shortContent,
    required this.onTap,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final String shortContent;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: messages.aiSummaryReportLabel,
      borderRadius: 16,
      color: const Color(0xFFF5F6F8),
      pressedColor: const Color(0xFFF8FAFC),
      border: Border.all(color: const Color(0xFFBDDAFC)),
      child: Container(
        height: 84,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            _AiReportBadge(label: messages.aiSummaryReportLabel),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                shortContent.isEmpty ? messages.noAiReportHint : shortContent,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFFB06A3B),
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: Color(0xFFF59E0B),
                shape: BoxShape.circle,
              ),
              child: const ComicIcon(
                LucideIcons.arrowRight,
                size: 18,
                color: Color(0xFF6B4B2A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiReportBadge extends StatelessWidget {
  const _AiReportBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5DA4F5), Color(0xFFF59E0B)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.label,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// AI 消息卡片：封面 + 标题 + 时间 + 关注标签（可选相关度角标）。
class CameraAiMessageTile extends StatelessWidget {
  const CameraAiMessageTile({
    required this.event,
    required this.onTap,
    this.showScore = false,
    this.pinned = false,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final AiMessageEvent event;
  final VoidCallback onTap;

  /// 搜索结果样式：显示相关度角标、正文两行。
  final bool showScore;

  /// 未开通 AI 时的置顶识别条（封面模糊 + 升级按钮）。
  final bool pinned;

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final hasVideo = event.hasCloudVideo;
    final focusText = event.focusTitles
        .map((title) => title.startsWith('#') ? title : '#$title')
        .join('  ');
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: event.title,
      borderRadius: 16,
      color: pinned ? const Color(0xFFF1F7FF) : const Color(0xFFFFFFFF),
      pressedColor: const Color(0xFFF3F4F6),
      border: Border.all(
        color: pinned ? const Color(0xFFCFE0F5) : const Color(0xFFE5E7EB),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _MessageCover(event: event, pinned: pinned, hasVideo: hasVideo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title.isEmpty
                              ? messages.sceneChangedLabel
                              : event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.cardTitle,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      if (showScore && event.scoreDescription.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _ScoreBadge(
                          score: event.scoreDescription,
                          messages: messages,
                        ),
                      ],
                    ],
                  ),
                  if (showScore && event.content.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      event.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    _formatTime(event.startUtc.toLocal()),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                  if (focusText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      focusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF1978E4),
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                  // 置顶识别条兼作全能 AI 升级入口：补一行宠物摄像头口径的
                  // 引导语，避免整卡看起来只是「通用安防摄像头」的一条事件。
                  if (pinned) ...[
                    const SizedBox(height: 4),
                    Text(
                      messages.pinnedAiGuideLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF1978E4),
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}';
  }
}

class _MessageCover extends StatelessWidget {
  const _MessageCover({
    required this.event,
    required this.pinned,
    required this.hasVideo,
  });

  final AiMessageEvent event;
  final bool pinned;
  final bool hasVideo;

  @override
  Widget build(BuildContext context) {
    final image = PetNetworkImage(
      url: event.imageUrl,
      fallback: const DeviceLiveImage(type: DeviceKind.camera, detail: true),
      loadingFallback: const DeviceLiveImage(
        type: DeviceKind.camera,
        detail: true,
      ),
      // 显示盒 92×68，按既有「96dp→192」约定约显示宽×DPR 解码降采样。
      decodeWidth: 184,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        height: 68,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            if (pinned) const ColoredBox(color: Color(0x66FFFFFF)),
            if (hasVideo)
              const Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: EdgeInsets.all(5),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x7A0F172A),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 24,
                      child: ComicIcon(
                        LucideIcons.play,
                        size: 16,
                        color: PetColors.onCoral,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score, required this.messages});

  /// 接口下发的相关度原值（选色按它判定，不随语言变化）。
  final String score;

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final color = switch (score.trim()) {
      '高度相关' => const Color(0xFF1978E4),
      '相关' => const Color(0xFFF5A65B),
      _ => const Color(0xFFD9B98A),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        messages.scoreDisplayLabel(score),
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.micro,
          fontWeight: PetTextWeight.bold,
        ),
      ),
    );
  }
}

/// 升级全能 AI 弹窗（消息列表置顶识别条 / 搜索 / 总结次数不足共用）。
class CameraAiUpgradePromptDialog extends StatelessWidget {
  const CameraAiUpgradePromptDialog({
    required this.onUpgrade,
    required this.onClose,
    this.title,
    this.subtitle,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  /// 弹窗标题；留空时取目录里的通用标题。
  final String? title;

  /// 弹窗副标题；留空时取目录里的通用副标题。
  final String? subtitle;

  final CameraMessageCatalog messages;
  final VoidCallback onUpgrade;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F6F8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFBDDAFC)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              // 用户口径 2026-10-29：「所有的弹窗关闭按钮，大小统一，位置统一」——
              // 不再单独用 32dp 软面片，统一走共享关闭钮。
              child: PrototypeDialogCloseButton(
                semanticLabel: messages.closeLabel,
                onPressed: onClose,
              ),
            ),
            const SizedBox(height: 6),
            const SizedBox(
              width: 64,
              height: 64,
              child: MaoqiuButlerOrb(size: 64),
            ),
            const SizedBox(height: 14),
            Text(
              title ?? messages.upgradeAiAlertTitle,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.pageTitle,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle ?? messages.upgradeAiAlertSubtitle,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 24),
            CameraAiPrimaryButton(
              label: messages.upgradeAiServiceLabel,
              height: 46,
              onTap: onUpgrade,
            ),
          ],
        ),
      ),
    );
  }
}

/// 新增/编辑自定义关注弹窗。
class CameraAiFocusEditorDialog extends StatefulWidget {
  const CameraAiFocusEditorDialog({
    super.key,
    this.item,
    this.messages = const CameraMessageCatalog.chinese(),
  });

  final AiCustomFocusItem? item;

  final CameraMessageCatalog messages;

  @override
  State<CameraAiFocusEditorDialog> createState() =>
      _CameraAiFocusEditorDialogState();
}

class _CameraAiFocusEditorDialogState extends State<CameraAiFocusEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.item?.title ?? '');
    _contentController = TextEditingController(
      text: widget.item?.content ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 34),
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
              widget.item == null
                  ? messages.newCustomFocusTitle
                  : messages.editCustomFocusTitle,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              maxLength: 4,
              decoration: InputDecoration(
                labelText: messages.focusNameFieldLabel,
                counterText: '',
                filled: true,
                fillColor: const Color(0xFFF5F8FC),
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              maxLines: 3,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: messages.focusContentFieldLabel,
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
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: messages.cancelLabel,
                    borderRadius: 20,
                    // 扁平弱行动档（用户 2026-12）：暖中性平色面 + 次级墨字，
                    // 42dp 高 / 圆角 20 / 字号一行未动。
                    color: PetFlatButtons.softFace,
                    pressedColor: const Color(0xFFEFE7E0),
                    child: SizedBox(
                      height: 42,
                      child: Center(
                        child: Text(
                          messages.cancelLabel,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetFlatButtons.softInk,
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
                    label: messages.saveLabel,
                    height: 42,
                    onTap: () {
                      final title = _titleController.text.trim();
                      final content = _contentController.text.trim();
                      if (title.isEmpty || content.isEmpty) {
                        cameraAiToast(context, messages.focusRequiredHint);
                        return;
                      }
                      // 关注名称是公开展示的 UGC：命中内容安全词库时不保存（不发请求）。
                      // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
                      // 服务端 `device_rpc` 会用同一套词表独立判定。
                      if (shortNameContainsSensitive(title)) {
                        cameraAiToast(context, messages.focusNameSensitive);
                        return;
                      }
                      Navigator.of(
                        context,
                      ).pop((title: title, content: content));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 确认弹窗（删除关注 / 开通确认共用）。
Future<bool> showCameraAiConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确认',
  String cancelLabel = '取消',
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x450F172A),
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 34),
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.section,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: DeviceTapTarget(
                      onTap: () => Navigator.of(dialogContext).pop(false),
                      semanticLabel: cancelLabel,
                      borderRadius: 20,
                      // 扁平弱行动档（用户 2026-12）：暖中性平色面 + 次级墨字。
                      color: PetFlatButtons.softFace,
                      pressedColor: const Color(0xFFEFE7E0),
                      child: SizedBox(
                        height: 42,
                        child: Center(
                          child: Text(
                            cancelLabel,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetFlatButtons.softInk,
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
                      label: confirmLabel,
                      height: 42,
                      onTap: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// 自定义关注网格：新增卡 + 关注卡；传 [onReorder] 时支持长按拖动排序。
class CameraAiFocusGrid extends StatelessWidget {
  const CameraAiFocusGrid({
    required this.items,
    required this.saving,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onSwitch,
    this.onReorder,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final List<AiCustomFocusItem> items;
  final bool saving;
  final VoidCallback onAdd;
  final ValueChanged<AiCustomFocusItem> onEdit;
  final ValueChanged<AiCustomFocusItem> onDelete;
  final void Function(AiCustomFocusItem item, bool enabled) onSwitch;
  final void Function(int fromIndex, int toIndex)? onReorder;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final reorder = onReorder;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final itemWidth = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: 12,
          children: [
            CameraAiAddFocusCard(
              width: itemWidth,
              count: items.length,
              onTap: onAdd,
              messages: messages,
            ),
            for (var index = 0; index < items.length; index++)
              if (reorder != null)
                CameraAiDraggableFocusCard(
                  index: index,
                  itemWidth: itemWidth,
                  item: items[index],
                  color: _cardColor(index),
                  enabled: !saving,
                  onEdit: () => onEdit(items[index]),
                  onDelete: () => onDelete(items[index]),
                  onSwitch: (value) => onSwitch(items[index], value),
                  onReorder: reorder,
                  messages: messages,
                )
              else
                CameraAiFocusCard(
                  width: itemWidth,
                  item: items[index],
                  color: _cardColor(index),
                  enabled: !saving,
                  onEdit: () => onEdit(items[index]),
                  onDelete: () => onDelete(items[index]),
                  onSwitch: (value) => onSwitch(items[index], value),
                  messages: messages,
                ),
          ],
        );
      },
    );
  }

  static Color _cardColor(int index) {
    const colors = <Color>[
      Color(0xFFFFF9F9),
      Color(0xFFF5F6F8),
      Color(0xFFF0FFF8),
      Color(0xFFFFFCF2),
    ];
    return colors[index % colors.length];
  }
}

/// 新增重点关注占位卡。
class CameraAiAddFocusCard extends StatelessWidget {
  const CameraAiAddFocusCard({
    required this.width,
    required this.count,
    required this.onTap,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final double width;
  final int count;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: messages.addKeyFocusLabel,
      borderRadius: 14,
      color: const Color(0xFFFFF9F9),
      pressedColor: const Color(0xFFF8FAFC),
      border: Border.all(color: const Color(0xFFE5E7EB)),
      child: SizedBox(
        width: width,
        height: 138,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const ComicIcon(
              LucideIcons.plus,
              size: 30,
              color: Color(0xFF1978E4),
            ),
            const SizedBox(height: 12),
            Text(
              messages.addKeyFocusLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '($count/10)',
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 可长按拖动的重点关注卡。
class CameraAiDraggableFocusCard extends StatelessWidget {
  const CameraAiDraggableFocusCard({
    required this.index,
    required this.itemWidth,
    required this.item,
    required this.color,
    required this.enabled,
    required this.onEdit,
    required this.onDelete,
    required this.onSwitch,
    required this.onReorder,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final int index;
  final double itemWidth;
  final AiCustomFocusItem item;
  final Color color;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onSwitch;
  final void Function(int fromIndex, int toIndex) onReorder;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => onReorder(details.data, index),
      builder: (context, candidateData, rejectedData) {
        final hovering = candidateData.isNotEmpty;
        return LongPressDraggable<int>(
          data: index,
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.92,
              child: CameraAiFocusCard(
                width: itemWidth,
                item: item,
                color: color,
                enabled: false,
                onEdit: () {},
                onDelete: () {},
                onSwitch: (_) {},
                messages: messages,
              ),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.4,
            child: CameraAiFocusCard(
              width: itemWidth,
              item: item,
              color: color,
              enabled: false,
              onEdit: () {},
              onDelete: () {},
              onSwitch: (_) {},
              messages: messages,
            ),
          ),
          child: AnimatedScale(
            scale: hovering ? 0.97 : 1,
            duration: const Duration(milliseconds: 120),
            child: CameraAiFocusCard(
              width: itemWidth,
              item: item,
              color: color,
              enabled: enabled,
              onEdit: onEdit,
              onDelete: onDelete,
              onSwitch: onSwitch,
              messages: messages,
            ),
          ),
        );
      },
    );
  }
}

/// 重点关注内容卡：标题 + 开关 + 描述 + 编辑/删除。
class CameraAiFocusCard extends StatelessWidget {
  const CameraAiFocusCard({
    required this.width,
    required this.item,
    required this.color,
    required this.enabled,
    required this.onEdit,
    required this.onDelete,
    required this.onSwitch,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final double width;
  final AiCustomFocusItem item;
  final Color color;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onSwitch;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 138,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              // 2026-10-30 全 App 开关统一成 [PetSwitch]（原来这里是缩放 0.75 的
              // `CupertinoSwitch`）。
              PetSwitch(
                value: item.enabled,
                enabled: enabled,
                onChanged: enabled ? onSwitch : null,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              item.content,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ),
          Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    messages.editLabel,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF1978E4),
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDelete,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    messages.deleteLabel,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.danger,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 内容区小节标题行（对齐 xiaohe 的 `_ReportTitleRow`）：标题图标 + 文字。
///
/// AI 总结列表页与详情页**逐字相同**的两份私有实现收敛到此处（AGENTS §56）：
/// 图标、间距、字号/字重与无障碍语义完全一致，仅标题文案由调用方传入。
class CameraAiSectionTitle extends StatelessWidget {
  const CameraAiSectionTitle({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          'assets/ai/ai_report_important_tip.png',
          width: 24,
          height: 24,
          // 108×108 素材进 24×24 盒：按展示尺寸×DPR 解码降采样。
          cacheWidth: decodeWidthFor(context, 24),
          errorBuilder: (_, _, _) => const ComicIcon(
            LucideIcons.sparkles,
            color: Color(0xFF1978E4),
            size: 22,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          title,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.bodyLarge,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ],
    );
  }
}

/// §56/§58 共享组件：原先在多个页面里各有一份逐字相同的私有实现，
/// 收敛到此处（改一处即影响全部使用方）。视觉/布局/语义逐字不变。

class CameraAiLockedUpgradeBar extends StatelessWidget {
  const CameraAiLockedUpgradeBar({
    required this.onTap,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 安全区折进**底色面之内**的内距：条的近白面一直铺到屏幕底，下面不漏页面底色
    // （2026-11-19 吸底条适配复核，见 [CameraAiPageScaffold.bodyOwnsBottomInset]）。
    final safeBottom = petFooterSafeBottom(context);
    return Container(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 14 + safeBottom),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: CameraAiPrimaryButton(
        label: messages.upgradeAiServiceLabel,
        onTap: onTap,
      ),
    );
  }
}

/// §56/§58 共享组件：原先在多个页面里各有一份逐字相同的私有实现，
/// 收敛到此处（改一处即影响全部使用方）。视觉/布局/语义逐字不变。

class CameraAiReadonlyNotice extends StatelessWidget {
  const CameraAiReadonlyNotice({
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: [
          const MaoqiuButlerOrb(size: 96),
          const SizedBox(height: 14),
          Text(
            messages.readonlyNotice,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }
}

/// §56/§58 共享组件：原先在多个页面里各有一份逐字相同的私有实现，
/// 收敛到此处（改一处即影响全部使用方）。视觉/布局/语义逐字不变。

/// 「今日重点关注」条目卡片（对齐 xiaohe 的 _PrimarySummaryCard）：
/// 标题行右侧「N条」徽标 + 描述 + 右侧「查看」按钮。
class CameraAiPrimaryItemCard extends StatelessWidget {
  const CameraAiPrimaryItemCard({
    required this.item,
    required this.onView,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final AiSummaryPrimaryItem item;
  final VoidCallback onView;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return CameraAiCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    Text(
                      messages.messageCountLabel(item.messageCount),
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.label,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  item.content,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DeviceTapTarget(
            onTap: onView,
            semanticLabel: messages.viewKeyMessagesSemantic(item.title),
            borderRadius: 14,
            // 扁平「品牌水洗」档（用户 2026-12）：浅珊瑚底 + 珊瑚深字；
            // 内容撑开的芯片不加发丝描边（会涨 2dp），圆角 14 / 内距 / 字号未动。
            color: PetFlatButtons.washFace,
            pressedColor: const Color(0xFFFFD3BC),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(
                messages.viewLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetFlatButtons.washInk,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
