import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 单台摄像机「成功拉流后抓到的最后真实一帧」的内存快照状态。
final class CameraSnapshotState {
  const CameraSnapshotState({this.bytes, this.capturedAt});

  /// JPEG 编码的真实画面字节；为 null 表示尚未抓取（卡片回退占位图）。
  final Uint8List? bytes;

  /// 抓取时刻，便于调试/日志。
  final DateTime? capturedAt;
}

/// 以 deviceId 键控的摄像头实时快照控制器。
///
/// 页面在「首次拉到流 + 离开直播页」两个时机抓帧并写入；设备卡片监听本
/// provider，有真实帧则用真实画面作背景，否则回退占位图。快照保存在内存中，
/// App 会话内有效（重启后自动回退占位图），不引入额外文件缓存依赖。
final class CameraSnapshotControllerNotifier
    extends Notifier<CameraSnapshotState> {
  @override
  CameraSnapshotState build() => const CameraSnapshotState();

  void store(Uint8List bytes) {
    if (bytes.isEmpty) return;
    state = CameraSnapshotState(
      bytes: Uint8List.fromList(bytes),
      capturedAt: DateTime.now(),
    );
  }

  void clear() => state = const CameraSnapshotState();
}

final cameraSnapshotProvider =
    NotifierProvider.family<
      CameraSnapshotControllerNotifier,
      CameraSnapshotState,
      String
    >((_) => CameraSnapshotControllerNotifier());
