/// 「我的 → 已购权益」的用户可见文案（云回看）。
library;

import '../config/app_config.dart';

final class PetCommerceMessageCatalog {
  const PetCommerceMessageCatalog(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 页面标题 / 我的页入口。
  String get purchasedTitle => _english ? 'Purchases' : '已购权益';

  /// 分段标题：云回看（按设备）。
  String get purchasedCloudSection => _english ? 'Cloud playback' : '云回看';

  /// 设备名为空（且没有 license）时的占位。
  String get purchasedDeviceFallback => _english ? 'Device' : '设备';

  /// 云回看：单台设备一行。[days] 为 0 时只显示到期日（服务端没读到快照天数）。
  String purchasedCloudDevice(String deviceName, int days, String expires) {
    if (days > 0) {
      return _english
          ? '$deviceName · $days days · expires $expires'
          : '$deviceName · $days 天 · 到期 $expires';
    }
    return _english
        ? '$deviceName · expires $expires'
        : '$deviceName · 到期 $expires';
  }

  /// 云回看：没有任何生效中的设备套餐。
  String get purchasedCloudLocked => _english ? 'Not active' : '未开通';

  /// 加载中（首帧拉取真实汇总）。
  String get purchasedLoading => _english ? 'Loading…' : '正在加载…';

  /// 加载失败。
  String get purchasedLoadFailed =>
      _english ? 'Could not load purchases. Please try again.' : '加载失败，请稍后重试';

  /// 重试（重新拉一次汇总）。
  String get purchasedRetry => _english ? 'Retry' : '重试';

  /// 空态。
  String get purchasedEmpty => _english ? 'Nothing purchased yet' : '还没有已购内容';

  /// 顶部凭证卡的眉标。
  String get purchasedHeroEyebrow =>
      _english ? 'MEIQIU PET · PURCHASES' : '煤球宠物 · 权益凭证';

  /// 凭证卡下方的分区标题。
  String get purchasedSectionTitle => _english ? 'My entitlements' : '我的权益';

  /// 顶部凭证卡的大数字单位；英文按数量区分单复数。
  String purchasedActiveEntitlementsUnit(int count) {
    if (!_english) return '项权益生效中';
    return count == 1 ? 'active entitlement' : 'active entitlements';
  }

  /// 顶部凭证卡的副行：生效权益，用「 · 」连接。
  ///
  /// [hasCloud] 为真但 [cloudDays] 为空（服务端没给到期时间）时只说「生效中」，
  /// 不编一个天数。形象只在**已生效**时补一句，避免出现「大数字说 1 项生效、
  /// 副行却说暂无权益」的自相矛盾。
  String purchasedHeroSubtitle({required bool hasCloud, int? cloudDays}) {
    final parts = <String>[];
    if (hasCloud) {
      if (cloudDays != null && cloudDays > 0) {
        parts.add(
          _english
              ? 'Cloud playback $cloudDays days left'
              : '云回看剩余 $cloudDays 天',
        );
      } else if (cloudDays != null) {
        parts.add(purchasedDaysLeft(cloudDays));
      } else {
        parts.add(purchasedCloudActive);
      }
    }
    if (parts.isEmpty) return purchasedNoActiveEntitlements;
    return parts.join(' · ');
  }

  /// 一项生效权益都没有时的顶部副行。
  String get purchasedNoActiveEntitlements =>
      _english ? 'No active entitlements yet' : '暂无生效中的权益';

  /// 状态胶囊：已解锁。
  String get purchasedStatusUnlocked => _english ? 'Unlocked' : '已解锁';

  /// 状态胶囊：部分解锁。
  String get purchasedStatusPartial => _english ? 'Partial' : '部分解锁';

  /// 状态胶囊：未解锁。
  String get purchasedStatusLocked => _english ? 'Locked' : '未解锁';

  /// 顶部凭证卡的「云回看」小胶囊：生效 / 未开通。
  String purchasedCloudChip({required bool active}) {
    if (active) return purchasedCloudSection;
    return _english ? 'Cloud playback off' : '云回看未开通';
  }

  /// 云回看的生效态。
  String get purchasedCloudActive => _english ? 'Active' : '生效中';

  /// 云回看套餐天数：`7 天` / `7 days`。
  String purchasedCloudDays(int days) => _english ? '$days days' : '$days 天';

  /// 云回看设备摘要：设备名 + 可选天数（不带到期日）。
  String purchasedCloudDeviceSummary(String deviceName, int days) {
    if (days <= 0) return deviceName;
    return _english ? '$deviceName · $days days' : '$deviceName · $days 天';
  }

  /// 权益到期文案，主要给日期行做无障碍语义。
  String purchasedExpiresOn(String expires) =>
      _english ? 'Expires $expires' : '到期 $expires';

  /// 大号倒计时下方 / 右侧的单位（不重复数字）。
  String get purchasedDaysLeftUnit => _english ? 'days left' : '天后到期';

  /// 完整倒计时文案：`29 天后到期` / `今天到期` / `已到期`。
  String purchasedDaysLeft(int days) {
    if (days > 0) {
      return _english ? '$days days left' : '$days 天后到期';
    }
    if (days == 0) return _english ? 'Expires today' : '今天到期';
    return _english ? 'Expired' : '已到期';
  }
}
