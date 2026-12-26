import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/camera_providers.dart';
import '../config/app_config.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_pressable.dart';
import 'album_photo_picker.dart';
import 'camera_messages.dart';
import 'pet_camera.dart';

/// 全 App 唯一的拍照页视图：参考微信相机，全屏取景 + 左上关闭 +
/// 黑底三栏（闪光灯 / 白色大快门 / 相册）。
///
/// 本组件只管拍照交互；照片由谁消费、拍完确认后做什么，均由调用方通过回调决定。
/// 拍后确认态复用同一块黑底区域，保留各业务原有的确认文案与识别流程。
class PetCameraCaptureView extends ConsumerStatefulWidget {
  const PetCameraCaptureView({
    super.key,
    required this.language,
    required this.hint,
    required this.keyPrefix,
    required this.capturedPhoto,
    required this.onCameraPhotoCaptured,
    required this.onAlbumPhotoPicked,
    required this.onRetake,
    required this.onConfirm,
    required this.confirmLabel,
    required this.onClose,
    this.confirmBadgeLabel,
    this.confirmSemanticLabel,
    this.confirmationNote,
    this.title,
    this.recognizing = false,
    this.recognizingTitle,
    this.recognizingSubtitle,
    this.onCancelRecognition,
    this.driverFactory,
    this.safeTop,
    this.safeBottom,
  });

  final AppLanguage language;

  /// 取景时的拍摄引导；各业务按自己的拍摄对象给。
  final String hint;

  /// 本组件的 ValueKey 前缀（根、取景框、快门、相册、返回等）。
  final String keyPrefix;

  /// 用户已选中的照片；为空时是实时取景态，非空时是拍后确认态。
  final Uint8List? capturedPhoto;

  final ValueChanged<Uint8List> onCameraPhotoCaptured;
  final ValueChanged<Uint8List> onAlbumPhotoPicked;

  /// 相机拍的照片点「重新拍摄」；相册选的会由本组件直接重新拉起相册。
  final VoidCallback onRetake;

  /// 拍后确认按钮；识别中 / 失败后的状态由调用方自己的业务状态决定。
  final VoidCallback onConfirm;

  final String confirmLabel;
  final String? confirmBadgeLabel;
  final String? confirmSemanticLabel;
  final String? confirmationNote;

  /// 顶部居中标题（如「拍照识别」）；为空时不占位。
  final String? title;

  /// 调用方是否已经把这张照片推进到识别中。
  final bool recognizing;
  final String? recognizingTitle;
  final String? recognizingSubtitle;

  /// 识别中左上角关闭键的动作；为空时沿用 [onClose]。
  final VoidCallback? onCancelRecognition;

  final VoidCallback onClose;

  /// 取景驱动；为空时从 [petCameraDriverFactoryProvider] 取，再兜底真机驱动。
  final PetCameraDriverFactory? driverFactory;

  /// 调用方已经算好的系统安全区；为空时取当前 MediaQuery。
  final double? safeTop;
  final double? safeBottom;

  @override
  ConsumerState<PetCameraCaptureView> createState() =>
      _PetCameraCaptureViewState();
}

class _PetCameraCaptureViewState extends ConsumerState<PetCameraCaptureView> {
  final _controller = PetCameraViewportController();
  final _albumPhotoPicker = PetPhotoPickCoordinator();

  PetCameraFlashMode _flashMode = PetCameraFlashMode.off;
  bool _capturing = false;
  bool _pickingAlbum = false;

  /// 当前照片是否由相册入口选入：决定确认态左侧写「重新拍摄」还是「重新选择」。
  bool _photoFromAlbum = false;

  /// 相册入口自己的 App 级提示：不依赖调用方是否提供了 toast 回调。
  CameraMessageCatalog get _messages => CameraMessageCatalog(widget.language);

  @override
  void initState() {
    super.initState();
    _controller.flashAvailable.addListener(_onFlashAvailabilityChanged);
  }

  void _onFlashAvailabilityChanged() {
    if (!mounted) return;
    if (_controller.flashAvailable.value ||
        _flashMode == PetCameraFlashMode.off) {
      return;
    }
    setState(() => _flashMode = PetCameraFlashMode.off);
  }

  @override
  void didUpdateWidget(PetCameraCaptureView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.capturedPhoto != null && widget.capturedPhoto == null) {
      _photoFromAlbum = false;
    }
  }

  @override
  void dispose() {
    _controller.flashAvailable.removeListener(_onFlashAvailabilityChanged);
    super.dispose();
  }

  Future<void> _capture() async {
    if (_capturing || _pickingAlbum || widget.capturedPhoto != null) return;
    setState(() => _capturing = true);
    final photo = await _controller.takePicture();
    if (!mounted) return;
    setState(() => _capturing = false);
    if (photo == null || photo.isEmpty) return;
    _photoFromAlbum = false;
    widget.onCameraPhotoCaptured(photo);
  }

  Future<void> _pickFromAlbum() async {
    if (_pickingAlbum || _capturing) return;
    setState(() => _pickingAlbum = true);
    final photo = await _albumPhotoPicker.pick(
      picker: ref.read(petPhotoPickerProvider),
      context: context,
      onFailure: () {
        if (!mounted) return;
        showFurballToast(
          context,
          message: _messages.photoSelectionFailedHint,
          variant: FurballToastVariant.error,
        );
      },
    );
    if (!mounted) return;
    setState(() => _pickingAlbum = false);
    if (photo == null || photo.isEmpty) return;
    _photoFromAlbum = true;
    widget.onAlbumPhotoPicked(photo);
  }

  void _retake() {
    if (_pickingAlbum || _capturing) return;
    if (_photoFromAlbum) {
      unawaited(_pickFromAlbum());
      return;
    }
    widget.onRetake();
  }

  void _cycleFlash() {
    if (!_controller.flashAvailable.value) return;
    setState(() {
      _flashMode = switch (_flashMode) {
        PetCameraFlashMode.off => PetCameraFlashMode.auto,
        PetCameraFlashMode.auto => PetCameraFlashMode.on,
        PetCameraFlashMode.on => PetCameraFlashMode.off,
      };
    });
  }

  void _close() {
    if (widget.recognizing) {
      (widget.onCancelRecognition ?? widget.onClose)();
      return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final driverFactory =
        widget.driverFactory ??
        ref.read(petCameraDriverFactoryProvider) ??
        createDevicePetCameraDriver;
    final insets = MediaQuery.paddingOf(context);
    final safeTop = widget.safeTop ?? insets.top;
    final safeBottom = widget.safeBottom ?? insets.bottom;
    final messages = _messages;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _controller.failure,
        _controller.permissionPending,
        _controller.flashAvailable,
      ]),
      builder: (context, _) {
        final failure = _controller.failure.value;
        // permissionPending 阶段取景框已经换成页面底色，压在上面的控件也要收起。
        final cameraBlocked =
            _controller.permissionPending.value ||
            (failure != null && failure != PetCameraFailureKind.captureFailed);
        final captured = widget.capturedPhoto;
        final hasCapturedPhoto = captured != null;
        final flashAvailable = _controller.flashAvailable.value;
        final flashMode = flashAvailable ? _flashMode : PetCameraFlashMode.off;
        final toolbarVisible = !cameraBlocked && !widget.recognizing;
        final title = widget.title?.trim();

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: cameraBlocked
                ? Brightness.dark
                : Brightness.light,
            statusBarBrightness: cameraBlocked
                ? Brightness.light
                : Brightness.dark,
            systemNavigationBarColor: PetCameraCaptureStyle.controlBar,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          child: Material(
            key: ValueKey(widget.keyPrefix),
            color: PetColors.canvas,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PetCameraViewport(
                  key: ValueKey('${widget.keyPrefix}-viewport'),
                  controller: _controller,
                  driverFactory: driverFactory,
                  capturedPhoto: captured,
                  flashMode: flashMode,
                  language: widget.language,
                ),
                if (!cameraBlocked && !hasCapturedPhoto && !widget.recognizing)
                  Positioned(
                    left: PetSpacing.s6,
                    right: PetSpacing.s6,
                    bottom:
                        safeBottom +
                        PetCameraCaptureStyle.controlBarHeight +
                        PetSpacing.s4,
                    child: IgnorePointer(
                      child: Text(
                        widget.hint,
                        key: ValueKey('${widget.keyPrefix}-hint'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: PetColors.surface,
                          fontSize: PetTextSize.bodyLarge,
                          fontWeight: PetTextWeight.bold,
                          shadows: [
                            Shadow(
                              color: PetCameraCaptureStyle.hintShadow,
                              offset: Offset(0, 1),
                              blurRadius: PetCameraCaptureStyle.hintShadowBlur,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (title != null && title.isNotEmpty)
                  Positioned(
                    top: safeTop + PetSpacing.s3,
                    left: PetSpacing.s12,
                    right: PetSpacing.s12,
                    child: IgnorePointer(
                      child: Semantics(
                        header: true,
                        child: SizedBox(
                          height: PetSizes.touchTarget,
                          child: Center(
                            child: Text(
                              title,
                              key: ValueKey('${widget.keyPrefix}-title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: PetType.fixedTextScaler,
                              style: TextStyle(
                                color: cameraBlocked
                                    ? PetColors.text
                                    : PetColors.surface,
                                fontSize: PetTextSize.section,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.bold,
                                shadows: cameraBlocked
                                    ? null
                                    : const [
                                        Shadow(
                                          color:
                                              PetCameraCaptureStyle.hintShadow,
                                          offset: Offset(0, 1),
                                          blurRadius: PetCameraCaptureStyle
                                              .hintShadowBlur,
                                        ),
                                      ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (widget.recognizing)
                  Positioned.fill(
                    child: _RecognizingOverlay(
                      title:
                          widget.recognizingTitle ??
                          messages.cameraRecognizingFallbackLabel,
                      subtitle: widget.recognizingSubtitle,
                    ),
                  ),
                Positioned(
                  top: safeTop + PetSpacing.s3,
                  left: PetSpacing.s3,
                  child: _CameraCloseButton(
                    key: ValueKey('${widget.keyPrefix}-back'),
                    label: messages.closeLabel,
                    color: cameraBlocked ? PetColors.text : PetColors.surface,
                    backdrop: !cameraBlocked,
                    onTap: _close,
                  ),
                ),
                if (toolbarVisible)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: hasCapturedPhoto
                        ? _ReviewBar(
                            key: ValueKey('${widget.keyPrefix}-bottom-panel'),
                            safeBottom: safeBottom,
                            retakeLabel: _photoFromAlbum
                                ? messages.cameraChooseAgainLabel
                                : messages.cameraRetakeLabel,
                            confirmLabel: widget.confirmLabel,
                            confirmSemanticLabel:
                                widget.confirmSemanticLabel ??
                                widget.confirmLabel,
                            confirmBadgeLabel: widget.confirmBadgeLabel,
                            confirmationNote: widget.confirmationNote,
                            retakeKey: ValueKey('${widget.keyPrefix}-retake'),
                            confirmKey: ValueKey('${widget.keyPrefix}-confirm'),
                            onRetake: _retake,
                            onConfirm: widget.onConfirm,
                          )
                        : _CameraControlBar(
                            key: ValueKey('${widget.keyPrefix}-bottom-panel'),
                            safeBottom: safeBottom,
                            flashMode: flashMode,
                            flashAvailable: flashAvailable,
                            flashKey: ValueKey('${widget.keyPrefix}-flash'),
                            shutterKey: ValueKey('${widget.keyPrefix}-shutter'),
                            albumKey: ValueKey('${widget.keyPrefix}-album'),
                            shutterSemanticLabel:
                                messages.cameraCaptureSemanticLabel,
                            albumSemanticLabel:
                                messages.cameraAlbumSemanticLabel,
                            albumLabel: messages.albumPickLabel,
                            flashLabel: switch (flashMode) {
                              PetCameraFlashMode.off =>
                                messages.cameraFlashOffLabel,
                              PetCameraFlashMode.auto =>
                                messages.cameraFlashAutoLabel,
                              PetCameraFlashMode.on =>
                                messages.cameraFlashOnLabel,
                            },
                            flashSemanticLabel: switch (flashMode) {
                              PetCameraFlashMode.off =>
                                messages.cameraFlashOffSemanticLabel,
                              PetCameraFlashMode.auto =>
                                messages.cameraFlashAutoSemanticLabel,
                              PetCameraFlashMode.on =>
                                messages.cameraFlashOnSemanticLabel,
                            },
                            flashUnavailableSemanticLabel:
                                messages.cameraFlashUnavailableSemanticLabel,
                            capturing: _capturing || _pickingAlbum,
                            onFlash: _cycleFlash,
                            onShutter: () => unawaited(_capture()),
                            onAlbum: () => unawaited(_pickFromAlbum()),
                          ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CameraCloseButton extends StatelessWidget {
  const _CameraCloseButton({
    super.key,
    required this.label,
    required this.color,
    required this.backdrop,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool backdrop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      semanticLabel: label,
      borderRadius: PetRadius.round,
      onTap: onTap,
      child: SizedBox.square(
        dimension: PetSizes.touchTarget,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: backdrop
                  ? PetCameraCaptureStyle.closeBackdrop
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: PetSizes.touchTarget - PetSpacing.s1,
              child: Center(
                child: MiuixIcon(
                  vector: MiuixIcons.os4.close,
                  tint: color,
                  size: PetCameraCaptureStyle.flashIconSize,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraControlBar extends StatelessWidget {
  const _CameraControlBar({
    super.key,
    required this.safeBottom,
    required this.flashMode,
    required this.flashAvailable,
    required this.flashKey,
    required this.shutterKey,
    required this.albumKey,
    required this.shutterSemanticLabel,
    required this.albumSemanticLabel,
    required this.albumLabel,
    required this.flashLabel,
    required this.flashSemanticLabel,
    required this.flashUnavailableSemanticLabel,
    required this.capturing,
    required this.onFlash,
    required this.onShutter,
    required this.onAlbum,
  });

  final double safeBottom;
  final PetCameraFlashMode flashMode;
  final bool flashAvailable;
  final Key flashKey;
  final Key shutterKey;
  final Key albumKey;
  final String shutterSemanticLabel;
  final String albumSemanticLabel;
  final String albumLabel;
  final String flashLabel;
  final String flashSemanticLabel;
  final String flashUnavailableSemanticLabel;
  final bool capturing;
  final VoidCallback onFlash;
  final VoidCallback onShutter;
  final VoidCallback onAlbum;

  @override
  Widget build(BuildContext context) {
    final enabled = !capturing;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PetCameraCaptureStyle.controlBar,
        border: Border(
          top: BorderSide(
            color: PetCameraCaptureStyle.controlBarHairline,
            width: 1,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: safeBottom),
        child: SizedBox(
          height: PetCameraCaptureStyle.controlBarHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: _FlashControl(
                    key: flashKey,
                    mode: flashMode,
                    label: flashLabel,
                    semanticLabel: flashAvailable
                        ? flashSemanticLabel
                        : flashUnavailableSemanticLabel,
                    enabled: enabled && flashAvailable,
                    onTap: onFlash,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: _ShutterButton(
                    key: shutterKey,
                    semanticLabel: shutterSemanticLabel,
                    enabled: enabled,
                    onTap: onShutter,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: _CameraIconControl(
                    key: albumKey,
                    semanticLabel: albumSemanticLabel,
                    enabled: enabled,
                    onTap: onAlbum,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MiuixIcon(
                          vector: MiuixIcons.os4.album,
                          tint: PetColors.surface,
                          size: PetCameraCaptureStyle.albumIconSize,
                        ),
                        const SizedBox(
                          height: PetCameraCaptureStyle.flashLabelGap,
                        ),
                        _CameraControlLabel(label: albumLabel),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlashControl extends StatelessWidget {
  const _FlashControl({
    super.key,
    required this.mode,
    required this.label,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
  });

  final PetCameraFlashMode mode;
  final String label;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = mode == PetCameraFlashMode.off
        ? LucideIcons.zapOff
        : LucideIcons.zap;
    return _CameraIconControl(
      semanticLabel: semanticLabel,
      enabled: enabled,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: PetColors.surface,
            size: PetCameraCaptureStyle.flashIconSize,
          ),
          const SizedBox(height: PetCameraCaptureStyle.flashLabelGap),
          _CameraControlLabel(label: label),
        ],
      ),
    );
  }
}

class _CameraControlLabel extends StatelessWidget {
  const _CameraControlLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: PetColors.surface,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.fixed,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

class _CameraIconControl extends StatelessWidget {
  const _CameraIconControl({
    super.key,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
    required this.child,
  });

  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      semanticLabel: semanticLabel,
      borderRadius: PetRadius.round,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: SizedBox.square(
        dimension: PetCameraCaptureStyle.controlSlotSize,
        child: Center(
          child: Opacity(
            opacity: enabled ? 1 : PetCameraCaptureStyle.disabledOpacity,
            child: ExcludeSemantics(child: child),
          ),
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    super.key,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
  });

  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      semanticLabel: semanticLabel,
      borderRadius: PetRadius.round,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: SizedBox.square(
        dimension: PetCameraCaptureStyle.shutterTouchSize,
        child: Center(
          child: Opacity(
            opacity: enabled ? 1 : PetCameraCaptureStyle.disabledOpacity,
            child: Container(
              width: PetCameraCaptureStyle.shutterOuterSize,
              height: PetCameraCaptureStyle.shutterOuterSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: PetColors.surface,
                  width: PetCameraCaptureStyle.shutterRingWidth,
                ),
              ),
              child: Center(
                child: Container(
                  width: PetCameraCaptureStyle.shutterInnerSize,
                  height: PetCameraCaptureStyle.shutterInnerSize,
                  decoration: const BoxDecoration(
                    color: PetColors.surface,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewBar extends StatelessWidget {
  const _ReviewBar({
    super.key,
    required this.safeBottom,
    required this.retakeLabel,
    required this.confirmLabel,
    required this.confirmSemanticLabel,
    required this.retakeKey,
    required this.confirmKey,
    required this.onRetake,
    required this.onConfirm,
    this.confirmBadgeLabel,
    this.confirmationNote,
  });

  final double safeBottom;
  final String retakeLabel;
  final String confirmLabel;
  final String confirmSemanticLabel;
  final String? confirmBadgeLabel;
  final String? confirmationNote;
  final Key retakeKey;
  final Key confirmKey;
  final VoidCallback onRetake;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PetCameraCaptureStyle.controlBar,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          PetSpacing.s4,
          PetSpacing.s4,
          PetSpacing.s4,
          safeBottom + PetSpacing.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (confirmationNote case final note?) ...[
              Text(
                note,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetCameraCaptureStyle.reviewNoteInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
            ],
            Row(
              children: [
                Expanded(
                  child: _ReviewButton(
                    key: retakeKey,
                    label: retakeLabel,
                    primary: false,
                    onTap: onRetake,
                  ),
                ),
                const SizedBox(width: PetCameraCaptureStyle.reviewGap),
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _ReviewButton(
                        key: confirmKey,
                        label: confirmLabel,
                        semanticLabel: confirmSemanticLabel,
                        primary: true,
                        onTap: onConfirm,
                      ),
                      if (confirmBadgeLabel case final badge?)
                        Positioned(
                          top: -PetCameraCaptureStyle.badgeHeight / 2,
                          right: 0,
                          child: ExcludeSemantics(
                            child: _ConfirmCostBadge(label: badge),
                          ),
                        ),
                    ],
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

class _ReviewButton extends StatelessWidget {
  const _ReviewButton({
    super.key,
    required this.label,
    required this.primary,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;
  final String? semanticLabel;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      semanticLabel: semanticLabel ?? label,
      borderRadius: PetRadius.round,
      onTap: onTap,
      child: Container(
        height: PetSizes.controlMedium,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? PetColors.surface : null,
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(PetRadius.round),
          border: primary
              ? null
              : Border.all(
                  color: PetCameraCaptureStyle.secondaryButtonBorder,
                  width: 1,
                ),
        ),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: primary ? PetColors.text : PetColors.surface,
                  fontSize: PetTextSize.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 拍后确认按钮右上角的小价格角标（沿用既有价签口径）。
class _ConfirmCostBadge extends StatelessWidget {
  const _ConfirmCostBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PetCameraCaptureStyle.badgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: PetColors.surfaceBorder, width: 1),
        boxShadow: PetShadows.sm,
      ),
      child: Text(
        label,
        maxLines: 1,
        style: const TextStyle(
          color: PetColors.coralDeep,
          fontSize: PetTextSize.label,
          height: PetTextHeight.fixed,
          fontWeight: PetTextWeight.heavy,
          fontFamily: PetFonts.sans,
        ),
      ),
    );
  }
}

class _RecognizingOverlay extends StatelessWidget {
  const _RecognizingOverlay({required this.title, required this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PetColors.modalScrim,
      child: Center(
        child: Semantics(
          label: subtitle == null ? title : '$title $subtitle',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(
                dimension: PetCameraCaptureStyle.recognizingSpinnerSize,
                child: CircularProgressIndicator(
                  color: PetColors.surface,
                  strokeWidth: PetCameraCaptureStyle.recognizingStrokeWidth,
                ),
              ),
              const SizedBox(height: PetSpacing.s4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PetColors.surface,
                  fontSize: PetTextSize.section,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              if (subtitle case final text?) ...[
                const SizedBox(height: PetSpacing.s1),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PetCameraCaptureStyle.reviewNoteInk,
                    fontSize: PetTextSize.label,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
