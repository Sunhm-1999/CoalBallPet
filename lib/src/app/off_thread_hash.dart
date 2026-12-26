// 按体积分流的 sha256（下载素材的内容校验用）。
//
// 两个消费方都要在落盘前核对「内容是否与清单一致」：
//   - `home/pet_animation_cache.dart`：待机动图 / 静态首帧；
//   - `learning/pet_learning_video_cache.dart`：教学视频与封面。
// 实现只留这一份（AGENTS §56：同构基础设施必须收敛为单一实现）。

import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

/// 超过这个体积的字节在**后台 isolate** 里算 sha256。
///
/// 待机动图单支 0.4~2.0 MB、教学视频单条 ≤ 2 MB：一次哈希是 5~15 ms 的主线程
/// 阻塞，正好卡在「切宠物 / 进课程页」那一帧上；静态首帧、封面这类 15~35 KB 的
/// 小文件为它起一次 isolate 反而更亏，所以按体积分流。
const int kOffThreadHashThresholdBytes = 256 * 1024;

/// 算十六进制 sha256：小文件就地算，大文件在后台 isolate 算（见
/// [kOffThreadHashThresholdBytes]）。**两条分支的结果逐字相同**。
Future<String> offThreadSha256Hex(Uint8List bytes) async {
  if (bytes.length < kOffThreadHashThresholdBytes) {
    return sha256.convert(bytes).toString();
  }
  return compute(_offThreadSha256HexInIsolate, bytes);
}

/// [compute] 的入口：必须是顶层函数，参数与返回值都要能跨 isolate 传递。
String _offThreadSha256HexInIsolate(Uint8List bytes) =>
    sha256.convert(bytes).toString();
