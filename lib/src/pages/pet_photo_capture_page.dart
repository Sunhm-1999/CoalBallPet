import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camera/pet_camera_capture.dart';
import '../config/app_config.dart';

/// 「拍一张照片」的全屏相机页：拉起相机取景，按下快门后把照片字节交给调用方；
/// 用户按返回则 pop null。
///
/// 取景骨架、权限 / 失败恢复、快门、闪光灯与相册入口都在
/// [PetCameraCaptureView] 里；本页只负责拍后确认 / 识别这两个业务状态，
/// 以及把最终动作交回调用方。拍照查食物与其他全屏拍照入口都用这一份页面。
class PetPhotoCapturePage extends ConsumerStatefulWidget {
  const PetPhotoCapturePage({
    required this.hint,
    required this.language,
    required this.confirmLabel,
    required this.onConfirm,
    this.keyPrefix = 'pet-photo-capture',
    this.recognizingLabel,
    this.confirmationNote,
    this.confirmBadgeLabel,
    this.confirmSemanticLabel,
    this.beforeConfirm,
    super.key,
  });

  /// 取景时的拍摄引导。
  final String hint;

  /// 相机权限 / 不可用提示的语言。
  final AppLanguage language;

  /// 本页全部测试 key 的前缀。
  final String keyPrefix;

  /// 拍后确认按钮的文案。
  final String confirmLabel;

  /// 点「确认」后执行的业务动作（如识别食物）；期间页内转圈并挡住重复点击。
  ///
  /// 由调用方在该回调里完成识别并进入下一页（本页在回调结束前一直显示识别态）。
  final Future<void> Function(BuildContext context, Uint8List photo) onConfirm;

  /// 确认后页内转圈时压在照片上的说明（如「正在识别…」）。
  final String? recognizingLabel;

  /// 只在照片确认态显示的业务说明，由调用方提供。
  final String? confirmationNote;

  /// 确认按钮右上角那枚小价签文案（如「20毛球」）。
  final String? confirmBadgeLabel;

  /// 确认按钮的读屏语义；带价格角标时由调用方把消耗也写进来。
  final String? confirmSemanticLabel;

  /// 点「确认」后、进入识别态之前的一次拦截；返回 false 时留在确认态。
  final Future<bool> Function(BuildContext context)? beforeConfirm;

  @override
  ConsumerState<PetPhotoCapturePage> createState() =>
      _PetPhotoCapturePageState();
}

class _PetPhotoCapturePageState extends ConsumerState<PetPhotoCapturePage> {
  Uint8List? _captured;
  bool _recognizing = false;

  void _capture(Uint8List photo) {
    setState(() {
      _captured = photo;
      _recognizing = false;
    });
  }

  void _retake() {
    if (_recognizing) return;
    setState(() => _captured = null);
  }

  Future<void> _confirm() async {
    final photo = _captured;
    if (photo == null || _recognizing) return;
    final beforeConfirm = widget.beforeConfirm;
    if (beforeConfirm != null) {
      final proceed = await beforeConfirm(context);
      if (!proceed || !mounted) return;
    }
    setState(() => _recognizing = true);
    try {
      await widget.onConfirm(context, photo);
    } finally {
      // 调用方一般在回调里 pushReplacement 进下一页，本页随即销毁。
      if (mounted) setState(() => _recognizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PetCameraCaptureView(
      language: widget.language,
      hint: widget.hint,
      keyPrefix: widget.keyPrefix,
      capturedPhoto: _captured,
      onCameraPhotoCaptured: _capture,
      onAlbumPhotoPicked: _capture,
      onRetake: _retake,
      onConfirm: () => unawaited(_confirm()),
      confirmLabel: widget.confirmLabel,
      confirmationNote: widget.confirmationNote,
      confirmBadgeLabel: widget.confirmBadgeLabel,
      confirmSemanticLabel: widget.confirmSemanticLabel,
      recognizing: _recognizing,
      recognizingTitle: widget.recognizingLabel,
      onClose: () => Navigator.of(context).pop(),
    );
  }
}
