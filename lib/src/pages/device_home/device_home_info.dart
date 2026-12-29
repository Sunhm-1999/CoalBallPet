import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';

import '../../device/device_messages.dart';
import '../../theme/pet_tokens.dart';
import '../../theme/pet_typography.dart';
import '../../widgets/furball_toast.dart';
import '../devices_common_tap.dart';
import 'device_home_models.dart';

/// 设备主页产品图右上角的「设备信息」入口。
///
/// 设备编号（license）、产品型号、固件版本都是多行、可能较长的可核对信息：
/// [Tooltip] 自动消失且不能承载交互，不适合；这里改用点击后在按钮旁锚定展开的
/// 气泡卡片，方便停留阅读并逐项复制。产品图本身不绑定点击，避免滑动列表时误触，
/// 入口也有明确的图标与读屏语义。
class DeviceHomeInfoButton extends StatelessWidget {
  const DeviceHomeInfoButton({
    required this.device,
    required this.messages,
    super.key,
  });

  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext buttonContext) {
        return DeviceTapTarget(
          onTap: () => _openInfo(buttonContext),
          semanticLabel: messages.deviceInfoActionSemantics,
          borderRadius: PetRadius.round,
          color: PetColors.surface,
          pressedColor: PetColors.surfaceMuted,
          border: Border.all(color: PetColors.surfaceBorder),
          boxShadow: PetShadows.xs,
          child: SizedBox.square(
            dimension: DeviceHomeInfoMetrics.triggerSize,
            child: Center(
              child: MiuixIcon(
                vector: MiuixIcons.os4.info,
                size: DeviceHomeInfoMetrics.triggerIconSize,
                tint: PetColors.coral,
              ),
            ),
          ),
        );
      },
    );
  }

  void _openInfo(BuildContext buttonContext) {
    final RenderObject? renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final Rect anchorRect =
        renderObject.localToGlobal(Offset.zero) & renderObject.size;
    unawaited(
      showDeviceHomeInfoPopover(
        buttonContext,
        anchorRect: anchorRect,
        device: device,
        messages: messages,
      ),
    );
  }
}

/// 打开锚定在触发按钮旁侧的设备基础信息气泡。
///
/// 点击空白遮罩、气泡内关闭按钮或系统返回都会关闭；打开期间不与下方页面抢点击。
Future<void> showDeviceHomeInfoPopover(
  BuildContext context, {
  required Rect anchorRect,
  required DeviceHomeDevice device,
  required DeviceMessageCatalog messages,
}) {
  final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: messages.deviceInfoDismissSemantics,
    barrierColor: Colors.transparent,
    transitionDuration: reduceMotion ? Duration.zero : PetMotion.fast,
    transitionBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          if (reduceMotion) return child;
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
            child: child,
          );
        },
    pageBuilder:
        (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return _DeviceInfoPopover(
            anchorRect: anchorRect,
            device: device,
            messages: messages,
          );
        },
  );
}

class _DeviceInfoPopover extends StatelessWidget {
  const _DeviceInfoPopover({
    required this.anchorRect,
    required this.device,
    required this.messages,
  });

  final Rect anchorRect;
  final DeviceHomeDevice device;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final List<_DeviceInfoField> fields = <_DeviceInfoField>[
      _DeviceInfoField(label: messages.deviceIdLabel, value: device.license),
      _DeviceInfoField(
        label: messages.deviceModelLabel,
        value: device.productModel,
      ),
      _DeviceInfoField(
        label: messages.firmwareVersionLabel,
        value: device.firmwareVersion,
      ),
    ];
    return CustomSingleChildLayout(
      delegate: _DeviceInfoPopoverLayoutDelegate(
        anchorRect: anchorRect,
        insets: media.padding,
      ),
      child: Semantics(
        namesRoute: true,
        container: true,
        label: messages.deviceInfoTitle,
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: DeviceHomeInfoMetrics.popoverPadding,
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.card),
            border: Border.all(color: PetColors.surfaceBorder),
            boxShadow: PetShadows.card,
          ),
          child: Builder(
            builder: (BuildContext contentContext) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            messages.deviceInfoTitle,
                            style: PetTypography.section,
                          ),
                        ),
                        const SizedBox(width: DeviceHomeInfoMetrics.headerGap),
                        DeviceTapTarget(
                          onTap: () => Navigator.of(contentContext).maybePop(),
                          semanticLabel: messages.deviceInfoDismissSemantics,
                          borderRadius: PetRadius.round,
                          pressedColor: PetColors.surfaceMuted,
                          child: SizedBox.square(
                            dimension: DeviceHomeInfoMetrics.actionButtonSize,
                            child: Center(
                              child: MiuixIcon(
                                vector: MiuixIcons.os4.close,
                                size: DeviceHomeInfoMetrics.actionIconSize,
                                tint: PetColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: DeviceHomeInfoMetrics.headerGap),
                    for (
                      int index = 0;
                      index < fields.length;
                      index++
                    ) ...<Widget>[
                      if (index > 0)
                        const SizedBox(height: DeviceHomeInfoMetrics.rowGap),
                      _DeviceInfoRow(field: fields[index], messages: messages),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DeviceInfoField {
  const _DeviceInfoField({required this.label, required this.value});

  final String label;
  final String value;
}

class _DeviceInfoRow extends StatelessWidget {
  const _DeviceInfoRow({required this.field, required this.messages});

  final _DeviceInfoField field;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final String value = field.value.trim();
    final bool hasValue = value.isNotEmpty;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: DeviceHomeInfoMetrics.rowMinHeight,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  field.label,
                  style: PetTypography.caption.copyWith(
                    color: PetColors.textSecondary,
                  ),
                ),
                const SizedBox(height: DeviceHomeInfoMetrics.labelValueGap),
                Text(
                  hasValue ? value : messages.deviceInfoUnavailable,
                  softWrap: true,
                  style: PetTypography.body.copyWith(
                    color: hasValue ? PetColors.text : PetColors.textTertiary,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ),
          ),
          if (hasValue) ...<Widget>[
            const SizedBox(width: DeviceHomeInfoMetrics.copyGap),
            DeviceTapTarget(
              onTap: () => _copy(context, value),
              semanticLabel: messages.copySemantics(field.label),
              borderRadius: PetRadius.sm,
              pressedColor: PetColors.surfaceMuted,
              child: SizedBox.square(
                dimension: DeviceHomeInfoMetrics.actionButtonSize,
                child: Center(
                  child: MiuixIcon(
                    vector: MiuixIcons.os4.copy,
                    size: DeviceHomeInfoMetrics.actionIconSize,
                    tint: PetColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    showFurballToast(
      context,
      message: messages.infoCopiedNotice,
      duration: const Duration(milliseconds: 1500),
    );
  }
}

class _DeviceInfoPopoverLayoutDelegate extends SingleChildLayoutDelegate {
  const _DeviceInfoPopoverLayoutDelegate({
    required this.anchorRect,
    required this.insets,
  });

  final Rect anchorRect;
  final EdgeInsets insets;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double maxWidth = math.max(
      0,
      constraints.maxWidth -
          insets.horizontal -
          DeviceHomeInfoMetrics.screenMargin * 2,
    );
    final double maxHeight = math.max(
      0,
      constraints.maxHeight -
          insets.vertical -
          DeviceHomeInfoMetrics.screenMargin * 2,
    );
    final double width = math.min(
      DeviceHomeInfoMetrics.popoverMaxWidth,
      maxWidth,
    );
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double minLeft = insets.left + DeviceHomeInfoMetrics.screenMargin;
    final double maxLeft = math.max(
      minLeft,
      size.width -
          insets.right -
          DeviceHomeInfoMetrics.screenMargin -
          childSize.width,
    );
    final double preferredLeft = anchorRect.right - childSize.width;
    final double left = preferredLeft.clamp(minLeft, maxLeft).toDouble();

    final double minTop = insets.top + DeviceHomeInfoMetrics.screenMargin;
    final double maxTop = math.max(
      minTop,
      size.height -
          insets.bottom -
          DeviceHomeInfoMetrics.screenMargin -
          childSize.height,
    );
    double top = anchorRect.bottom + DeviceHomeInfoMetrics.anchorGap;
    if (top > maxTop) {
      top = anchorRect.top - DeviceHomeInfoMetrics.anchorGap - childSize.height;
    }
    top = top.clamp(minTop, maxTop).toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(covariant _DeviceInfoPopoverLayoutDelegate oldDelegate) {
    return oldDelegate.anchorRect != anchorRect || oldDelegate.insets != insets;
  }
}
