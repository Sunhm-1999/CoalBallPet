import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../app/providers/device_ui_providers.dart';

enum UserGender { male, female, private }

const _unset = Object();

final class UserProfileCenterState {
  const UserProfileCenterState({
    this.avatarPath,
    this.gender,
    this.birthday,
    this.email = '',
  });

  final String? avatarPath;
  final UserGender? gender;
  final DateTime? birthday;
  final String email;

  UserProfileCenterState copyWith({
    Object? avatarPath = _unset,
    Object? gender = _unset,
    Object? birthday = _unset,
    String? email,
  }) {
    return UserProfileCenterState(
      avatarPath: identical(avatarPath, _unset)
          ? this.avatarPath
          : avatarPath as String?,
      gender: identical(gender, _unset) ? this.gender : gender as UserGender?,
      birthday: identical(birthday, _unset)
          ? this.birthday
          : birthday as DateTime?,
      email: email ?? this.email,
    );
  }

  Map<String, Object?> toStorageJson() => <String, Object?>{
    'avatarPath': avatarPath,
    'gender': gender?.name,
    'birthdayMs': birthday?.millisecondsSinceEpoch,
    'email': email,
  };

  factory UserProfileCenterState.fromStorageJson(Map<String, Object?> json) {
    final rawGender = json['gender'];
    final birthdayMs = json['birthdayMs'];
    return UserProfileCenterState(
      avatarPath: switch (json['avatarPath']) {
        final String value when value.trim().isNotEmpty => value,
        _ => null,
      },
      gender: _parseGender(rawGender),
      birthday: birthdayMs is int
          ? DateTime.fromMillisecondsSinceEpoch(birthdayMs)
          : null,
      email: switch (json['email']) {
        final String value => value.trim(),
        _ => '',
      },
    );
  }
}

final userProfileCenterProvider =
    NotifierProvider.family<
      UserProfileCenterNotifier,
      UserProfileCenterState,
      String
    >(UserProfileCenterNotifier.new);

final class UserProfileCenterNotifier extends Notifier<UserProfileCenterState> {
  UserProfileCenterNotifier(this.userId);

  final String userId;
  bool _hydrated = false;
  bool _written = false;

  String get _storageKey => 'user_profile_center_v1_${_safeKey(userId)}';

  @override
  UserProfileCenterState build() {
    unawaited(_hydrate());
    return const UserProfileCenterState();
  }

  Future<void> _hydrate() async {
    if (_hydrated) return;
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      final raw = prefs.getString(_storageKey);
      if (!ref.mounted || _hydrated) return;
      _hydrated = true;
      if (_written || raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = UserProfileCenterState.fromStorageJson(
        Map<String, Object?>.from(decoded),
      );
    } on Object {
      _hydrated = true;
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setString(_storageKey, jsonEncode(state.toStorageJson()));
    } on Object {
      // 本地资料落盘失败不阻断当前操作，用户可在下次进入时重试。
    }
  }

  void setGender(UserGender gender) {
    _written = true;
    state = state.copyWith(gender: gender);
    unawaited(_persist());
  }

  void setBirthday(DateTime birthday) {
    _written = true;
    state = state.copyWith(
      birthday: DateTime(birthday.year, birthday.month, birthday.day),
    );
    unawaited(_persist());
  }

  void setEmail(String email) {
    _written = true;
    state = state.copyWith(email: email.trim());
    unawaited(_persist());
  }

  /// 把相册选出的照片落到本机账号目录，并更新当前资料快照。
  ///
  /// 服务端账号资料接口当前只支持昵称，头像先按账号维度保存在应用私有目录；
  /// 同一账号再次进入时直接读取，不重复请求网络。
  Future<bool> setAvatar(Uint8List bytes) async {
    if (bytes.isEmpty) return false;
    try {
      final root = await getApplicationSupportDirectory();
      final directory = Directory('${root.path}/user_profile_avatars');
      if (!directory.existsSync()) {
        await directory.create(recursive: true);
      }
      final file = File(
        '${directory.path}/avatar_${_safeKey(userId)}_'
        '${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await file.writeAsBytes(bytes, flush: true);

      final previous = state.avatarPath;
      _written = true;
      state = state.copyWith(avatarPath: file.path);
      await _persist();
      await _deleteOwnedAvatar(previous, directory);
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> _deleteOwnedAvatar(String? previous, Directory directory) async {
    if (previous == null || previous.isEmpty) return;
    try {
      final candidate = File(previous);
      if (candidate.parent.absolute.path != directory.absolute.path) return;
      if (candidate.existsSync()) candidate.deleteSync();
    } on Object {
      // 旧头像清理失败不影响新头像展示。
    }
  }

  /// 注销账号时删除本地头像、资料与对应的偏好键。
  Future<void> clear() async {
    _written = true;
    _hydrated = true;
    final previous = state.avatarPath;
    state = const UserProfileCenterState();
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      String? storedAvatarPath;
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['avatarPath'] is String) {
          storedAvatarPath = decoded['avatarPath'] as String;
        }
      }
      await prefs.remove(_storageKey);
      final root = await getApplicationSupportDirectory();
      await _deleteOwnedAvatar(
        storedAvatarPath ?? previous,
        Directory('${root.path}/user_profile_avatars'),
      );
    } on Object {
      // 清理失败不影响注销主流程。
    }
  }
}

final class ProfileNotificationsState {
  const ProfileNotificationsState({this.hasUnread = false});

  final bool hasUnread;
}

final profileNotificationsProvider =
    NotifierProvider.family<
      ProfileNotificationsNotifier,
      ProfileNotificationsState,
      String
    >(ProfileNotificationsNotifier.new);

/// 账号维度的消息已读状态。
///
/// 当前服务端没有消息中心接口，先承接客户端的系统提醒（账户安全提示）；
/// 后续接入服务端消息时，只需把未读来源替换为接口状态，红点与已读持久化不变。
final class ProfileNotificationsNotifier
    extends Notifier<ProfileNotificationsState> {
  ProfileNotificationsNotifier(this.userId);

  final String userId;
  bool _written = false;

  String get _storageKey => 'profile_notifications_read_v1_${_safeKey(userId)}';

  @override
  ProfileNotificationsState build() {
    unawaited(_hydrate());
    return const ProfileNotificationsState();
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      final read = prefs.getBool(_storageKey) ?? false;
      if (!ref.mounted || _written) return;
      state = ProfileNotificationsState(hasUnread: !read);
    } on Object {
      if (ref.mounted && !_written) {
        state = const ProfileNotificationsState(hasUnread: true);
      }
    }
  }

  void markRead() {
    _written = true;
    state = const ProfileNotificationsState();
    unawaited(_persistRead());
  }

  Future<void> _persistRead() async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.setBool(_storageKey, true);
    } on Object {
      // 已读持久化失败时不回滚当前内存态，避免红点立即闪回。
    }
  }

  Future<void> clear() async {
    _written = true;
    state = const ProfileNotificationsState();
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      await prefs.remove(_storageKey);
    } on Object {
      // 清理失败不影响注销主流程。
    }
  }
}

String _safeKey(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return 'current';
  return trimmed.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
}

UserGender? _parseGender(Object? raw) {
  if (raw is! String) return null;
  for (final value in UserGender.values) {
    if (value.name == raw) return value;
  }
  return null;
}
