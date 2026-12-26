import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_page_view.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../pet_share/pet_share_messages.dart';
import '../pet_share/pet_share_models.dart';
import '../pet_share/pet_share_page_controller_notifier.dart';
import '../pet_share/pet_share_qr.dart';
import '../pet_share/pet_share_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_pressable.dart';

import '../theme/pet_typography.dart';

typedef _PetSharePageView = ({
  PetSharePagePhase phase,
  PetShareOverview? overview,
  PetShareInvitation? invitation,
  String? error,
  bool refreshing,
  String? removingMemberUid,
});

class PetSharePage extends ConsumerStatefulWidget {
  const PetSharePage({
    required this.petName,
    this.petId,
    this.repository,
    this.messages,
    this.now,
    super.key,
  });

  final String petName;
  final String? petId;
  final PetShareRepository? repository;
  final PetShareMessageCatalog? messages;
  final DateTime Function()? now;

  @override
  ConsumerState<PetSharePage> createState() => _PetSharePageState();
}

class _PetSharePageState extends ConsumerState<PetSharePage> {
  bool _loadScheduled = false;

  /// 「保存二维码」进行中：本地瞬时 UI 状态，只影响按钮的禁用与文案。
  bool _savingQr = false;

  String get _petId => widget.petId ?? 'preview:${widget.petName}';

  /// 语言目录：页面可注入（测试/预览），否则跟随 `appConfigProvider` 的语言
  /// （与 `ref.read(petShareMessagesProvider)` 同源，避免文案双份漂移）。
  PetShareMessageCatalog get _messages =>
      widget.messages ?? ref.read(petShareMessagesProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    final result = await ref
        .read(petSharePageStateProvider.notifier)
        .load(petId: _petId);
    if (!mounted || result == null) return;
    switch (result) {
      case PetShareInvitationFailed(:final failure):
        if (failure.kind != PetShareFailureKind.cancelled) {
          _showToast(
            ref.read(petShareMessagesProvider).presentFailure(failure),
          );
        }
      case PetShareInvitationSucceeded():
        break;
    }
  }

  Future<void> _refreshInvitation() async {
    final result = await ref
        .read(petSharePageStateProvider.notifier)
        .refreshInvitation(petId: _petId);
    if (!mounted || result == null) return;
    final analytics = ref.read(analyticsClientProvider);
    switch (result) {
      case PetShareInvitationSucceeded():
        analytics.track(
          AnalyticsEventKey.qrRefreshResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.contentShare,
          flowId: AnalyticsFlowId.contentShare,
          params: const <String, Object?>{'ok': true},
        );
        _showToast(ref.read(petShareMessagesProvider).refreshed);
      case PetShareInvitationFailed(:final failure):
        if (failure.kind != PetShareFailureKind.cancelled) {
          analytics.track(
            AnalyticsEventKey.qrRefreshResult,
            etype: AnalyticsEtype.result,
            pageId: AnalyticsPageId.contentShare,
            flowId: AnalyticsFlowId.contentShare,
            params: <String, Object?>{
              'ok': false,
              'code': failure.serverCode ?? failure.kind.name.toUpperCase(),
            },
          );
          _showToast(
            ref.read(petShareMessagesProvider).presentFailure(failure),
          );
        }
    }
  }

  Future<void> _removeMember(PetShareMember member) async {
    final messages = _messages;
    final name = member.displayName?.trim().isEmpty ?? true
        ? messages.memberFallbackName
        : member.displayName!.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PetShareRemoveDialog(
        memberName: name,
        messages: messages,
        onCancel: () => Navigator.pop(dialogContext, false),
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ref
        .read(petSharePageStateProvider.notifier)
        .removeCaregiver(petId: _petId, member: member);
    if (!mounted || result == null) return;
    final analytics = ref.read(analyticsClientProvider);
    switch (result) {
      case PetShareActionSucceeded():
        analytics.track(
          AnalyticsEventKey.memberRemoveResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.contentShare,
          flowId: AnalyticsFlowId.contentShare,
          params: const <String, Object?>{'ok': true},
        );
        _showToast(ref.read(petShareMessagesProvider).memberRemoved);
      case PetShareActionFailed(:final failure):
        if (failure.kind != PetShareFailureKind.cancelled) {
          analytics.track(
            AnalyticsEventKey.memberRemoveResult,
            etype: AnalyticsEtype.result,
            pageId: AnalyticsPageId.contentShare,
            flowId: AnalyticsFlowId.contentShare,
            params: <String, Object?>{
              'ok': false,
              'code': failure.serverCode ?? failure.kind.name.toUpperCase(),
            },
          );
          _showToast(
            ref.read(petShareMessagesProvider).presentFailure(failure),
          );
        }
    }
  }

  /// 把分享二维码写进手机系统相册。
  ///
  /// 失败（无权限 / 平台不支持 / 相册写入异常）只提示，不改页面数据状态。
  Future<void> _saveQr() async {
    final messages = _messages;
    final payload = ref.read(petSharePageStateProvider).invitation?.qrPayload;
    if (payload == null || payload.isEmpty || _savingQr) return;
    setState(() => _savingQr = true);
    final analytics = ref.read(analyticsClientProvider);
    final saveWatch = Stopwatch()..start();
    try {
      final bytes = await renderPetShareQrPng(payload);
      final stamp = (widget.now ?? DateTime.now)().millisecondsSinceEpoch;
      await ref
          .read(systemGallerySaverProvider)
          .savePng(bytes, filename: 'maoqiu-pet-share-$stamp.png');
      saveWatch.stop();
      analytics.track(
        AnalyticsEventKey.qrSaveResult,
        etype: AnalyticsEtype.result,
        pageId: AnalyticsPageId.contentShare,
        flowId: AnalyticsFlowId.contentShare,
        params: <String, Object?>{
          'ok': true,
          'costMs': saveWatch.elapsedMilliseconds,
        },
      );
      _showToast(messages.savedQr);
    } on Object catch (error) {
      saveWatch.stop();
      analytics.track(
        AnalyticsEventKey.qrSaveResult,
        etype: AnalyticsEtype.result,
        pageId: AnalyticsPageId.contentShare,
        flowId: AnalyticsFlowId.contentShare,
        params: <String, Object?>{
          'ok': false,
          'code': error.runtimeType.toString(),
          'costMs': saveWatch.elapsedMilliseconds,
        },
      );
      _showToast(messages.saveFailed);
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  void _retry() => unawaited(_load());

  void _showToast(String message) {
    if (!mounted) return;
    showFurballToast(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      petSharePageStateProvider.select(
        (s) => (
          phase: s.phase,
          overview: s.overview,
          invitation: s.invitation,
          error: s.error,
          refreshing: s.refreshing,
          removingMemberUid: s.removingMemberUid,
        ),
      ),
    );
    return AnalyticsPageView(
      pageId: AnalyticsPageId.contentShare,
      flowId: AnalyticsFlowId.contentShare,
      entry: 'push',
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFF5F6F8),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(
                constraints.maxWidth,
                PetLayout.contentMaxWidth,
              );
              final safeTop = MediaQuery.paddingOf(context).top;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              return Center(
                child: SizedBox(
                  key: const ValueKey('pet-share-page'),
                  width: width,
                  height: constraints.maxHeight,
                  child: Stack(
                    children: [
                      const Positioned.fill(child: PetAppBackground()),
                      Positioned(
                        top: safeTop + PetSizes.pageHeaderHeight,
                        right: 0,
                        bottom: 0,
                        left: 0,
                        child: ClipRect(
                          child: SingleChildScrollView(
                            key: const PageStorageKey('pet-share-scroll'),
                            padding: EdgeInsets.fromLTRB(
                              18,
                              12,
                              18,
                              32 + safeBottom,
                            ),
                            child: _buildBody(state),
                          ),
                        ),
                      ),
                      Positioned(
                        top: safeTop,
                        right: 0,
                        left: 0,
                        height: PetSizes.pageHeaderHeight,
                        child: _PetShareHeader(
                          messages: _messages,
                          onBack: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(_PetSharePageView state) {
    final messages = _messages;
    if (state.phase == PetSharePagePhase.error && state.overview == null) {
      return _PetShareErrorState(messages: messages, onRetry: _retry);
    }
    final overview = state.overview;
    return Column(
      children: [
        _PetShareQrCard(
          petName: overview?.petName ?? widget.petName,
          qrPayload: state.invitation?.qrPayload,
          invitationReady: state.invitation != null,
          refreshing: state.refreshing,
          saving: _savingQr,
          messages: messages,
          onRefresh: _refreshInvitation,
          onSave: _saveQr,
        ),
        const SizedBox(height: 12),
        _PetShareMembersCard(
          members: overview?.members ?? const <PetShareMember>[],
          total: overview?.total ?? 0,
          removingMemberUid: state.removingMemberUid,
          messages: messages,
          onRemove: _removeMember,
        ),
      ],
    );
  }
}

class _PetShareHeader extends StatelessWidget {
  const _PetShareHeader({required this.messages, required this.onBack});

  final PetShareMessageCatalog messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('pet-share-header'),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: messages.backSemantics,
            child: GestureDetector(
              key: const ValueKey('pet-share-back'),
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Align(
                  alignment: Alignment.centerLeft,
                  // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一
                  // 口径），外层只留 42dp 版位。
                  child: SizedBox.square(
                    key: ValueKey('pet-share-back-visual'),
                    dimension: 42,
                    child: BackArrowIcon(),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            // 2026-11-24 用户口径（逐字）：「分享宠物页面的标题被挡住了一半，
            // 少了标题下面的一半」——原来这里钉了 `height: 20.8`，而标题是
            // `PetTextSize.pageTitle`（20）× `PetTextHeight.title`（1.35）＝ 27dp
            // 的行高，盒子比行高矮 6dp，文字下半截被裁掉。去掉固定高度，交给
            // 标题自己的行高（整行仍是 76dp 的页头，垂直居中不变）。
            child: Center(
              key: const ValueKey('pet-share-title'),
              child: Text(
                messages.pageTitle,
                maxLines: 1,
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.pageTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          const SizedBox(width: 44, height: 44),
        ],
      ),
    );
  }
}

class _PetShareQrCard extends StatelessWidget {
  const _PetShareQrCard({
    required this.petName,
    required this.qrPayload,
    required this.invitationReady,
    required this.refreshing,
    required this.saving,
    required this.messages,
    required this.onRefresh,
    required this.onSave,
  });

  final String petName;
  final String? qrPayload;
  final bool invitationReady;
  final bool refreshing;
  final bool saving;
  final PetShareMessageCatalog messages;
  final VoidCallback onRefresh;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pet-share-qr-card'),
      width: double.infinity,
      height: 381,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0F172A),
            offset: Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 20,
            right: 18,
            left: 18,
            height: 32,
            child: Text(
              messages.qrCardTitle(petName),
              maxLines: 1,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.pageTitle,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
                letterSpacing: 0,
              ),
            ),
          ),
          Positioned(
            top: 56,
            right: 18,
            left: 18,
            height: 18,
            child: Center(
              child: Text(
                messages.qrScanHint,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          Positioned(
            top: 89,
            left: 0,
            right: 0,
            child: Center(
              child: _PetShareQr(payload: qrPayload, messages: messages),
            ),
          ),
          Positioned(
            top: 275,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                key: const ValueKey('pet-share-expiry'),
                width: 96.375,
                height: 25,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF4F1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  invitationReady
                      ? messages.qrValidLabel
                      : messages.loadingLabel,
                  maxLines: 1,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF5A7F75),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.heavy,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 315,
            right: 18,
            left: 18,
            height: 46,
            child: Row(
              children: [
                Expanded(
                  child: _PetShareActionButton(
                    key: const ValueKey('pet-share-refresh'),
                    // 2026-11-24 用户口径（逐字）：「按钮应该文案也不要变呀」——
                    // 进行中不再把文案换成「刷新中…」，文案固定。
                    label: messages.refreshQrLabel,
                    semanticLabel: messages.refreshQrSemantics,
                    enabled: !refreshing,
                    onTap: onRefresh,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PetShareActionButton(
                    key: const ValueKey('pet-share-save'),
                    label: messages.saveQrLabel,
                    semanticLabel: messages.saveQrSemantics,
                    enabled: invitationReady && !saving,
                    onTap: onSave,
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

/// 二维码卡上的两枚行动按钮（刷新二维码 / 保存二维码）。
///
/// 两枚都走全 App 唯一的珊瑚玻璃胶囊 [PetPrimaryActionButton]：纯色珊瑚渐变 +
/// 3D 底座 + 阳光投影（用户口径 2026-10-30：「刷新二维码按钮应该也是纯色红色带
/// 投影的那种」——不再用弱化档分主次，两枚同档并列）；禁用 / 进行中态交给共享
/// 按钮统一呈现。
///
/// 用户口径 2026-10-30 前一条：「保存二维码按钮不是统一的那种」——此前这两枚是
/// 页面私有的扁平按钮面（[PetFlatButtonFace]），只有颜色、没有 3D 底座与投影。
class _PetShareActionButton extends StatelessWidget {
  const _PetShareActionButton({
    required this.label,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPrimaryActionButton(
      label: label,
      onTap: enabled ? onTap : null,
      // 2026-11-24 用户口径（逐字）：「点击分享二维码和保存二维码，按钮会变白色，
      // 按钮应该保持红色的呀」——进行中 / 不可用时只关点击，面片保持珊瑚主行动
      // （不再退成米白禁用底）。与「下一步」等按钮 2026-11-12 的口径一致。
      keepPrimaryFaceWhenDisabled: true,
      height: 46,
      radius: 14,
      fontSize: PetTextSize.body,
      semanticLabel: semanticLabel,
    );
  }
}

class _PetShareQr extends StatelessWidget {
  const _PetShareQr({this.payload, required this.messages});

  final String? payload;
  final PetShareMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('pet-share-qr'),
      width: 174,
      height: 174,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: PetColors.surface,
          border: Border.all(color: const Color(0xFFEADFD9)),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x144B372E),
              offset: Offset(0, 6),
              blurRadius: 16,
            ),
          ],
        ),
        child: payload == null
            ? Center(
                child: Text(
                  messages.loadingLabel,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              )
            : CustomPaint(
                painter: PetShareQrPainter(
                  image: buildPetShareQrImage(payload!),
                ),
              ),
      ),
    );
  }
}

class _PetShareMembersCard extends StatelessWidget {
  const _PetShareMembersCard({
    required this.members,
    required this.total,
    required this.removingMemberUid,
    required this.messages,
    required this.onRemove,
  });

  final List<PetShareMember> members;
  final int total;
  final String? removingMemberUid;
  final PetShareMessageCatalog messages;
  final ValueChanged<PetShareMember> onRemove;

  @override
  Widget build(BuildContext context) {
    final visibleMembers = members.take(2).toList(growable: false);
    return Container(
      key: const ValueKey('pet-share-members-card'),
      width: double.infinity,
      height: 211,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 9),
            blurRadius: 20,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 16,
            right: 14,
            left: 14,
            height: 58,
            child: _PetShareMembersHeader(total: total, messages: messages),
          ),
          if (visibleMembers.isEmpty)
            Positioned(
              top: 96,
              right: 14,
              left: 14,
              child: Center(
                child: Text(
                  messages.membersEmptyHint,
                  key: const ValueKey('pet-share-members-empty'),
                  maxLines: 1,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF94837B),
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            )
          else
            for (var index = 0; index < visibleMembers.length; index++)
              Positioned(
                top: 74 + index * 64,
                right: 14,
                left: 14,
                height: 64,
                child: _PetShareMemberRow(
                  member: visibleMembers[index],
                  removing:
                      removingMemberUid == visibleMembers[index].memberUserUid,
                  messages: messages,
                  onRemove: onRemove,
                ),
              ),
        ],
      ),
    );
  }
}

class _PetShareMembersHeader extends StatelessWidget {
  const _PetShareMembersHeader({required this.total, required this.messages});

  final int total;
  final PetShareMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 2,
          height: 24,
          child: Text(
            messages.membersTitle,
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
              letterSpacing: 0,
            ),
          ),
        ),
        // 2026-10-27 用户口径：「已分享给下面不要小文案」——原来这里还有一行
        // 「这些家人已加入宠物照护」（`membersHint`），整行已删除；标题与右侧人数胶囊不动。
        // 2026-11-24 用户口径（逐字）：「已分享给右边那个文案应该就是纯黑色的，
        // 也不要带绿色卡片背景」——人数不再放在浅绿胶囊里，改成纯黑文字，位置与
        // 占位尺寸保持不变（39×28，字号/字重沿用）。
        Positioned(
          top: 0,
          right: 2,
          child: SizedBox(
            key: const ValueKey('pet-share-member-count'),
            width: 39,
            height: 28,
            child: Center(
              child: Text(
                messages.membersCount(total),
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PetShareMemberRow extends StatelessWidget {
  const _PetShareMemberRow({
    required this.member,
    required this.removing,
    required this.messages,
    required this.onRemove,
  });

  final PetShareMember member;
  final bool removing;
  final PetShareMessageCatalog messages;
  final ValueChanged<PetShareMember> onRemove;

  @override
  Widget build(BuildContext context) {
    final name = member.displayName?.trim().isEmpty ?? true
        ? messages.memberFallbackName
        : member.displayName!.trim();
    final avatar = name.isEmpty
        ? messages.memberAvatarFallback
        : String.fromCharCode(name.runes.first);
    final joinedAt = member.joinedAt;
    final joinedLabel = joinedAt == null
        ? messages.memberJoinedLabel
        : messages.memberJoinedAt(joinedAt.month, joinedAt.day);
    return Row(
      children: [
        Container(
          key: ValueKey('pet-share-member-$avatar-avatar'),
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFF2F8FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            avatar,
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: Color(0xFFB56A45),
              fontSize: PetTextSize.label,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
              letterSpacing: 0,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                messages.memberSubtitle(joinedLabel),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: Color(0xFF94837B),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          enabled: !removing,
          label: messages.memberRemoveSemantics(name),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: removing ? null : () => onRemove(member),
            child: Container(
              key: ValueKey('pet-share-member-$avatar-remove'),
              width: 48,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                // 解绑成员是危险行动：扁平危险档（浅红底 + 发丝危险描边 + 危险字）；
                // 进行中换禁用档，几何与圆角不动。
                color: removing
                    ? PetFlatButtons.disabledFace
                    : PetFlatButtons.dangerFace,
                border: removing
                    ? null
                    : Border.all(
                        color: PetFlatButtons.dangerBorder,
                        width: PetFlatButtons.borderWidth,
                      ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                removing
                    ? messages.memberRemovingLabel
                    : messages.memberRemoveLabel,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: removing
                      ? PetFlatButtons.disabledInk
                      : PetFlatButtons.dangerInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PetShareRemoveDialog extends StatelessWidget {
  const _PetShareRemoveDialog({
    required this.memberName,
    required this.messages,
    required this.onCancel,
    required this.onConfirm,
  });

  final String memberName;
  final PetShareMessageCatalog messages;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const ValueKey('pet-share-remove-dialog'),
      backgroundColor: const Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              messages.removeDialogTitle(memberName),
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              messages.removeDialogBody,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _PetShareDialogButton(
                    key: const ValueKey('pet-share-remove-cancel'),
                    label: messages.removeDialogCancel,
                    primary: false,
                    onTap: onCancel,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PetShareDialogButton(
                    key: const ValueKey('pet-share-remove-confirm'),
                    label: messages.removeDialogConfirm,
                    primary: true,
                    onTap: onConfirm,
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

class _PetShareDialogButton extends StatelessWidget {
  const _PetShareDialogButton({
    required this.label,
    required this.primary,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 主行动（珊瑚）：材质走全 App 唯一的主行动按钮
    // （[PetPrimaryActionButton]，内部即扁平面）。几何沿用原值
    // （可见高 44、字号 14、字重 w800），圆角并入规范的 [PetRadius.control]；
    // 原实现是裸 `GestureDetector`（没有按压缩放），故 `feedback: none`。
    if (primary) {
      return PetPrimaryActionButton(
        label: label,
        onTap: onTap,
        height: 44,
        fontSize: PetTextSize.body,
        fontWeight: PetTextWeight.heavy,
        feedback: PetPressFeedback.none,
      );
    }
    // 次行动（「取消」）走扁平次行动档：白底 + 一条发丝暖描边 + 深墨字，不落影。
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PetFlatButtons.secondaryFace,
            border: Border.all(
              color: PetFlatButtons.secondaryBorder,
              width: PetFlatButtons.borderWidth,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.secondaryInk,
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class _PetShareErrorState extends StatelessWidget {
  const _PetShareErrorState({required this.messages, required this.onRetry});

  final PetShareMessageCatalog messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 120),
      child: Column(
        children: [
          Text(
            messages.loadFailedTitle,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 16),
          // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
          // 用户口径 2026-10-15）：几何沿用原值（120×44、字号 14、字重 w800），
          // 圆角并入规范的 [PetRadius.control]；原实现是裸 `GestureDetector`
          // （没有按压缩放），故 `feedback: none`。key 落在原来的几何盒上。
          SizedBox(
            key: const ValueKey('pet-share-retry'),
            width: 120,
            height: 44,
            child: PetPrimaryActionButton(
              label: messages.retryLabel,
              onTap: onRetry,
              height: 44,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
              semanticLabel: messages.retryLabel,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}
