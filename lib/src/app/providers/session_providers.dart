import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/auth_models.dart';
import '../../auth/session_restorer.dart';
import '../../network/api_transport_types.dart';
import 'app_providers.dart';
import 'device_ui_providers.dart';

final class SessionState {
  const SessionState({
    this.status = SessionRestoreState.noSession,
    this.profile,
  });

  final SessionRestoreState status;
  final UserProfile? profile;

  bool get isAuthenticated =>
      status == SessionRestoreState.authenticated ||
      status == SessionRestoreState.authenticatedWithoutPets;
}

class SessionNotifier extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionState();

  Future<SessionRestoreState> restore({
    RequestCancellation? cancellation,
  }) async {
    final restorer = ref.read(sessionRestorerProvider);
    final status = await restorer.restore(cancellation: cancellation);
    final profile = switch (restorer) {
      SessionProfileSnapshot snapshot => snapshot.restoredProfile,
      _ => null,
    };
    state = SessionState(status: status, profile: profile);
    return status;
  }

  void reset() {
    state = const SessionState();
  }

  /// 删除宠物成功后，清掉本地账号资料里仍指向它的 `currentPetId`。
  ///
  /// 服务端删除接口不返回新的 `currentPetId`，本地必须自己收口：否则下次冷启动
  /// 仍会把已删除的 `petId` 当 `preferredPetId` 带进首页初始化。`petCount` 同步
  /// 减一，避免「我的」页仍按旧数量展示。服务端仍是最终真源，后续资料刷新会覆盖。
  void clearCurrentPet(String petId) {
    final id = petId.trim();
    final profile = state.profile;
    if (id.isEmpty || profile == null || profile.currentPetId != id) return;
    state = SessionState(
      status: state.status,
      profile: userProfileWithoutCurrentPet(profile),
    );
  }
}

/// 复制一份账号资料并把 `currentPetId` 置空、`petCount` 减一。
///
/// 删除接口不返回新资料，`SessionNotifier` 与 `ProfileSnapshotNotifier` 两条本地
/// 快照都要按同一口径收口；集中在这里，避免两处各写一遍构造参数漂移。
UserProfile userProfileWithoutCurrentPet(UserProfile profile) => UserProfile(
  userId: profile.userId,
  displayName: profile.displayName,
  avatarUrl: profile.avatarUrl,
  maskedPhone: profile.maskedPhone,
  currentPetId: null,
  petCount: profile.petCount > 0 ? profile.petCount - 1 : 0,
);

final sessionStateProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// 当前登录账号手机号存储键。
const accountPhonePrefsKey = 'account_phone_v1';

/// 归一化手机号：只保留数字，并去掉 E.164 的 `86` 国家码。
///
/// 登录/注册页传入的是 11 位大陆裸号（`AuthInputRules.isMainlandChinaPhone`），
/// 网络层转成 `+86…`；这里两种写法都归一成裸号，便于按账号判定。
///
/// 规则本体收敛在 [AuthInputRules.normalizeNationalPhone]（账号邀请入参的 E.164
/// 转换要用同一份判定，不能另起第二份，见 AGENTS §57/§59）；本函数保留原有
/// 名字与语义，只做转发。
String normalizeAccountPhone(String? phone) =>
    AuthInputRules.normalizeNationalPhone(phone);

/// 从已打开的 [SharedPreferences] 恢复账号手机号；未持久化或取值非法时为 null。
String? loadAccountPhone(SharedPreferences prefs) {
  final raw = prefs.getString(accountPhonePrefsKey);
  final normalized = normalizeAccountPhone(raw);
  return normalized.length == 11 ? normalized : null;
}

/// 当前登录账号手机号（11 位大陆裸号），未登录/未记录时为 null。
///
/// 客户端本身拿不到完整手机号（服务端只下发脱敏号 `profile.maskedPhone`），
/// 因此由登录/注册成功时把用户输入的号码记到本地，退出登录/会话失效时清除。
/// 通过 `shared_preferences` 跨重启持久化，启动后由
/// `ui_preferences_bootstrap.dart` 异步恢复（§7.1 prefs 后置：首帧先用 null
/// 上屏，prefs 到达后原位写回）。
///
/// 只用于**本机展示口径**（首页按设备隐藏卡片的账号名单），不参与鉴权、
/// 不随请求上送，也不作为任何业务判定的依据。
final class AccountPhoneNotifier extends Notifier<String?> {
  AccountPhoneNotifier([this.initialPhone]);

  /// 启动时从本地恢复的手机号；未持久化过为 null。
  final String? initialPhone;

  /// 本次会话内是否已由登录/登出流程写过值；写过后启动恢复不再覆盖。
  bool _written = false;

  @override
  String? build() => initialPhone;

  /// 记录当前账号手机号（登录/注册成功）；传 null 表示清除（退出登录）。
  void set(String? phone) {
    _written = true;
    final normalized = normalizeAccountPhone(phone);
    final next = normalized.length == 11 ? normalized : null;
    state = next;
    unawaited(_persist(next));
  }

  /// 启动后异步恢复本地记录（§7.1 prefs 后置）：不落盘；
  /// 本次会话已由登录/登出流程写过值时保持该值。
  void restore(String? phone) {
    if (_written) return;
    state = phone;
  }

  Future<void> _persist(String? phone) async {
    try {
      final prefs = await ref.read(sharedPreferencesProvider);
      if (phone == null) {
        await prefs.remove(accountPhonePrefsKey);
      } else {
        await prefs.setString(accountPhonePrefsKey, phone);
      }
    } catch (_) {
      // 持久化失败不阻断 UI（如测试环境无插件实现）。
    }
  }
}

/// 当前登录账号手机号（未登录/未记录为 null）。
final accountPhoneProvider = NotifierProvider<AccountPhoneNotifier, String?>(
  AccountPhoneNotifier.new,
);
