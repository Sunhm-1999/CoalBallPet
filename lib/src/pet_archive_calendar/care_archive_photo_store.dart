import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// 照护事项照片的本机文件存储：照片文件放在应用文档目录下，按账号 / 宠物分目录。
///
/// 数据本体在 SharedPreferences，照片只保存路径，不把大图塞进本地键值。
final class CareArchivePhotoStore {
  const CareArchivePhotoStore();

  static const _rootDirName = 'pet_archive_calendar_photos_v1';
  static final Random _random = Random();

  Future<Directory> _root() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}${Platform.pathSeparator}$_rootDirName');
  }

  Future<Directory> _petDirectory(String accountId, String petId) async {
    final root = await _root();
    return Directory(
      '${root.path}${Platform.pathSeparator}${Uri.encodeComponent(accountId)}'
      '${Platform.pathSeparator}${Uri.encodeComponent(petId)}',
    );
  }

  Future<String> save({
    required Uint8List bytes,
    required String accountId,
    required String petId,
  }) async {
    final directory = await _petDirectory(accountId, petId);
    await directory.create(recursive: true);
    final name =
        'care_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(1 << 32)}.jpg';
    final file = File('${directory.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// 只删除确认位于本功能照片根目录内的文件，避免把外部路径误删。
  Future<void> deleteFile(String? path) async {
    final target = path?.trim() ?? '';
    if (target.isEmpty) return;
    final root = await _root();
    final rootPrefix = '${root.path}${Platform.pathSeparator}';
    if (!target.startsWith(rootPrefix)) return;
    try {
      final file = File(target);
      await file.delete();
    } on FileSystemException {
      // 清理失败不阻断用户已保存的数据。
    }
  }

  Future<void> deletePetDirectory(String accountId, String petId) async {
    try {
      final directory = await _petDirectory(accountId, petId);
      await directory.delete(recursive: true);
    } on FileSystemException {
      // 清理失败不阻断删除宠物流程。
    }
  }

  Future<void> deleteAccountDirectory(String accountId) async {
    try {
      final root = await _root();
      final directory = Directory(
        '${root.path}${Platform.pathSeparator}${Uri.encodeComponent(accountId)}',
      );
      await directory.delete(recursive: true);
    } on FileSystemException {
      // 清理失败不阻断账号退出流程。
    }
  }
}
