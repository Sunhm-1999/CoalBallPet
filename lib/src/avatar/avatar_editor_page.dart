import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/avatar_editor_tokens.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import 'avatar_crop_geometry.dart';
import 'avatar_editor_models.dart';
import 'avatar_image_codec.dart';
import 'avatar_messages.dart';

/// 全局头像编辑页。
///
/// 只负责让用户调整照片并输出裁好的 JPEG；照片怎么选、头像存到哪里由调用方处理。
class AvatarEditorPage extends StatefulWidget {
  const AvatarEditorPage({
    required this.imageBytes,
    required this.shape,
    required this.messages,
    super.key,
  });

  final Uint8List imageBytes;
  final AvatarEditorShape shape;
  final AvatarMessageCatalog messages;

  @override
  State<AvatarEditorPage> createState() => _AvatarEditorPageState();
}

class _AvatarEditorPageState extends State<AvatarEditorPage> {
  Uint8List? _preparedBytes;
  int _imageWidth = 0;
  int _imageHeight = 0;
  AvatarCropTransform _transform = const AvatarCropTransform();
  AvatarCropTransform _gestureStart = const AvatarCropTransform();
  bool _preparing = true;
  bool _prepareFailed = false;
  bool _exporting = false;

  AvatarMessageCatalog get _messages => widget.messages;

  bool get _hasReadyImage =>
      !_preparing &&
      !_prepareFailed &&
      _preparedBytes != null &&
      _imageWidth > 0 &&
      _imageHeight > 0;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    if (mounted) {
      setState(() {
        _preparing = true;
        _prepareFailed = false;
        _preparedBytes = null;
      });
    }
    try {
      final prepared = await prepareAvatarImage(widget.imageBytes);
      if (!mounted) return;
      await precacheImage(MemoryImage(prepared.bytes), context);
      if (!mounted) return;
      setState(() {
        _preparing = false;
        _preparedBytes = prepared.bytes;
        _imageWidth = prepared.width;
        _imageHeight = prepared.height;
        _transform = const AvatarCropTransform();
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _preparing = false;
        _prepareFailed = true;
      });
    }
  }

  void _cancel() {
    if (_exporting) return;
    Navigator.of(context).pop();
  }

  void _rotate() {
    if (!_hasReadyImage || _exporting) return;
    setState(() {
      _transform = AvatarCropGeometry.rotateClockwise(
        transform: _transform,
        imageWidth: _imageWidth,
        imageHeight: _imageHeight,
      );
    });
  }

  void _reset() {
    if (!_hasReadyImage || _exporting || _transform.isInitial) return;
    setState(() => _transform = const AvatarCropTransform());
  }

  void _handleScaleStart(ScaleStartDetails details) {
    if (!_hasReadyImage || _exporting) return;
    _gestureStart = _transform;
  }

  void _handleScaleUpdate(
    ScaleUpdateDetails details, {
    required Offset cropCenter,
    required double side,
  }) {
    if (!_hasReadyImage || _exporting || side <= 0) return;
    final focal = Offset(
      (details.localFocalPoint.dx - cropCenter.dx) / side,
      (details.localFocalPoint.dy - cropCenter.dy) / side,
    );
    setState(() {
      _transform = AvatarCropGeometry.scaleAtFocal(
        start: _gestureStart,
        focalVector: focal,
        scale: details.scale,
        imageWidth: _imageWidth,
        imageHeight: _imageHeight,
      );
    });
  }

  Future<void> _confirm() async {
    if (_exporting || !_hasReadyImage) return;
    final bytes = _preparedBytes!;
    final rect = AvatarCropGeometry.cropRectInRotatedImage(
      transform: _transform,
      imageWidth: _imageWidth,
      imageHeight: _imageHeight,
    );
    setState(() => _exporting = true);
    try {
      final cropped = await cropAndEncodeAvatar(
        AvatarCropPayload(
          sourceBytes: bytes,
          cropRect: rect,
          quarterTurns: _transform.quarterTurns,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(cropped);
    } on Object {
      if (!mounted) return;
      setState(() => _exporting = false);
      showFurballToast(
        context,
        message: _messages.exportFailed,
        variant: FurballToastVariant.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: AvatarEditorTokens.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AvatarEditorTokens.toolbarBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AvatarEditorTokens.background,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(child: _buildStage()),
              _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final closeInk = _exporting
        ? AvatarEditorTokens.disabledInk
        : AvatarEditorTokens.titleInk;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AvatarEditorTokens.topBarHeight,
      ),
      child: Padding(
        padding: AvatarEditorTokens.topBarPadding,
        child: Row(
          children: [
            SizedBox.square(
              dimension: AvatarEditorTokens.closeTouchSize,
              child: IconButton(
                key: const ValueKey('avatar-editor-close'),
                padding: EdgeInsets.zero,
                onPressed: _exporting ? null : _cancel,
                tooltip: _messages.cancelAction,
                icon: MiuixIcon(
                  vector: MiuixIcons.os4.close,
                  tint: closeInk,
                  size: AvatarEditorTokens.iconSize,
                ),
              ),
            ),
            Expanded(
              child: Text(
                _messages.editorTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PetTypography.pageTitle.copyWith(
                  color: AvatarEditorTokens.titleInk,
                ),
              ),
            ),
            const SizedBox(width: AvatarEditorTokens.closeTouchSize),
          ],
        ),
      ),
    );
  }

  Widget _buildStage() {
    if (_preparing) {
      return _StatusPanel(
        children: [
          const SizedBox.square(
            dimension: AvatarEditorTokens.loadingSize,
            child: CircularProgressIndicator(
              strokeWidth: AvatarEditorTokens.loadingStrokeWidth,
              color: AvatarEditorTokens.loadingInk,
            ),
          ),
          const SizedBox(height: AvatarEditorTokens.statusGap),
          Text(
            _messages.preparing,
            textAlign: TextAlign.center,
            style: PetTypography.bodyLarge.copyWith(
              color: AvatarEditorTokens.secondaryInk,
            ),
          ),
        ],
      );
    }
    if (_prepareFailed || !_hasReadyImage) {
      return _StatusPanel(
        children: [
          const Icon(
            LucideIcons.imageOff,
            size: AvatarEditorTokens.errorIconSize,
            color: AvatarEditorTokens.secondaryInk,
          ),
          const SizedBox(height: AvatarEditorTokens.statusGap),
          Text(
            _messages.prepareFailed,
            textAlign: TextAlign.center,
            style: PetTypography.bodyLarge.copyWith(
              color: AvatarEditorTokens.secondaryInk,
            ),
          ),
          const SizedBox(height: AvatarEditorTokens.statusGap),
          SizedBox(
            width: AvatarEditorTokens.retryWidth,
            height: AvatarEditorTokens.retryHeight,
            child: PetPrimaryActionButton(
              key: const ValueKey('avatar-editor-retry'),
              label: _messages.retryAction,
              onTap: _prepare,
              height: AvatarEditorTokens.retryHeight,
              radius: PetRadius.round,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableSide = math.min(
          constraints.maxWidth - AvatarEditorTokens.cropSideMargin * 2,
          constraints.maxHeight - AvatarEditorTokens.cropVerticalMargin * 2,
        );
        final side = availableSide
            .clamp(1.0, AvatarEditorTokens.maxCropSide)
            .toDouble();
        final cropCenter = constraints.biggest.center(Offset.zero);
        final imageWidth = _imageWidth.toDouble();
        final imageHeight = _imageHeight.toDouble();
        final coverScale = AvatarCropGeometry.unitCoverScale(
          _imageWidth,
          _imageHeight,
        );
        final scale = coverScale * _transform.zoom * side;
        final offset = _transform.offset * side;
        final matrix =
            Matrix4.translationValues(
                cropCenter.dx + offset.dx,
                cropCenter.dy + offset.dy,
                0,
              )
              ..multiply(
                Matrix4.rotationZ(_transform.quarterTurns * math.pi / 2),
              )
              ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
              ..multiply(
                Matrix4.translationValues(-imageWidth / 2, -imageHeight / 2, 0),
              );

        return Semantics(
          label: _messages.cropHint,
          child: GestureDetector(
            key: const ValueKey('avatar-editor-stage'),
            behavior: HitTestBehavior.opaque,
            onScaleStart: _exporting ? null : _handleScaleStart,
            onScaleUpdate: _exporting
                ? null
                : (details) => _handleScaleUpdate(
                    details,
                    cropCenter: cropCenter,
                    side: side,
                  ),
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: [
                  const ColoredBox(color: AvatarEditorTokens.stageBackground),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: imageWidth,
                    height: imageHeight,
                    child: Transform(
                      transform: matrix,
                      alignment: Alignment.topLeft,
                      child: Image.memory(
                        _preparedBytes!,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        width: imageWidth,
                        height: imageHeight,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _AvatarMaskPainter(
                          shape: widget.shape,
                          cropSide: side,
                          scrimColor: AvatarEditorTokens.cropScrim,
                          borderColor: AvatarEditorTokens.cropBorder,
                          borderWidth: AvatarEditorTokens.cropBorderWidth,
                          cornerRadiusRatio:
                              AvatarEditorTokens.cropCornerRadiusRatio,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    final canEdit = _hasReadyImage && !_exporting;
    final canConfirm = canEdit;
    final secondaryInk = canEdit
        ? AvatarEditorTokens.titleInk
        : AvatarEditorTokens.disabledInk;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AvatarEditorTokens.toolbarBackground,
        border: Border(
          top: BorderSide(
            color: AvatarEditorTokens.toolbarHairline,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AvatarEditorTokens.toolbarMinHeight,
          ),
          child: Padding(
            padding: AvatarEditorTokens.toolbarPadding,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _ToolbarAction(
                  key: const ValueKey('avatar-editor-cancel'),
                  label: _messages.cancelAction,
                  onTap: _exporting ? null : _cancel,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ToolbarAction(
                      key: const ValueKey('avatar-editor-rotate'),
                      label: _messages.rotateAction,
                      icon: Icon(
                        LucideIcons.rotateCw,
                        size: AvatarEditorTokens.iconSize,
                        color: secondaryInk,
                      ),
                      onTap: canEdit ? _rotate : null,
                    ),
                    const SizedBox(width: AvatarEditorTokens.toolbarItemGap),
                    _ToolbarAction(
                      key: const ValueKey('avatar-editor-reset'),
                      label: _messages.resetAction,
                      icon: MiuixIcon(
                        vector: MiuixIcons.os4.refresh,
                        tint: secondaryInk,
                        size: AvatarEditorTokens.iconSize,
                      ),
                      onTap: canEdit && !_transform.isInitial ? _reset : null,
                    ),
                  ],
                ),
                SizedBox(
                  width: AvatarEditorTokens.doneWidth,
                  height: AvatarEditorTokens.doneHeight,
                  child: PetPrimaryActionButton(
                    key: const ValueKey('avatar-editor-done'),
                    label: _messages.doneAction,
                    loading: _exporting,
                    onTap: canConfirm ? _confirm : null,
                    height: AvatarEditorTokens.doneHeight,
                    radius: PetRadius.round,
                    contentPadding: AvatarEditorTokens.donePadding,
                    semanticLabel: _messages.doneAction,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarAction extends StatelessWidget {
  const _ToolbarAction({
    required this.label,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final Widget? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final ink = enabled
        ? AvatarEditorTokens.titleInk
        : AvatarEditorTokens.disabledInk;
    return PetPressable(
      onTap: onTap,
      enabled: enabled,
      borderRadius: PetRadius.control,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      child: SizedBox(
        width: AvatarEditorTokens.toolbarItemMinWidth,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ?icon,
                if (icon != null)
                  const SizedBox(height: AvatarEditorTokens.toolbarItemGap),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: PetTypography.label.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AvatarEditorTokens.statusHorizontalPadding,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _AvatarMaskPainter extends CustomPainter {
  const _AvatarMaskPainter({
    required this.shape,
    required this.cropSide,
    required this.scrimColor,
    required this.borderColor,
    required this.borderWidth,
    required this.cornerRadiusRatio,
  });

  final AvatarEditorShape shape;
  final double cropSide;
  final Color scrimColor;
  final Color borderColor;
  final double borderWidth;
  final double cornerRadiusRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: cropSide,
      height: cropSide,
    );
    final cropPath = switch (shape) {
      AvatarEditorShape.circle => Path()..addOval(rect),
      AvatarEditorShape.roundedSquare =>
        Path()..addRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(cropSide * cornerRadiusRatio),
          ),
        ),
    };
    final fullPath = Path()..addRect(Offset.zero & size);
    final scrimPath = Path.combine(
      PathOperation.difference,
      fullPath,
      cropPath,
    );
    canvas
      ..drawPath(
        scrimPath,
        Paint()
          ..color = scrimColor
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      )
      ..drawPath(
        cropPath,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..isAntiAlias = true,
      );
  }

  @override
  bool shouldRepaint(covariant _AvatarMaskPainter oldDelegate) {
    return oldDelegate.shape != shape ||
        oldDelegate.cropSide != cropSide ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.cornerRadiusRatio != cornerRadiusRatio;
  }
}
