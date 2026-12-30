import 'dart:typed_data';

import 'happy_time_capture_file_io.dart'
    if (dart.library.html) 'happy_time_capture_file_web.dart'
    as implementation;

/// 把本轮发布的拍照 / 视频封面暂存为本地图片。
///
/// 当前展示页使用占位数据源，不把这些临时文件当作真实接口的长期存储。
Future<String?> saveHappyTimeTemporaryImage(
  Uint8List bytes, {
  String prefix = 'image',
}) {
  return implementation.saveHappyTimeTemporaryImage(bytes, prefix: prefix);
}
