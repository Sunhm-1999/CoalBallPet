import '../config/app_config.dart';
import 'pet_share_repository.dart';

final class PetShareMessageCatalog {
  const PetShareMessageCatalog(this.language);

  const PetShareMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get savedQr => _english ? 'QR code saved' : '分享二维码已保存';

  String get saveFailed => _english
      ? 'Could not save the QR code. Allow photo access and try again'
      : '保存失败，请在系统设置中允许访问相册后重试';

  String get refreshed => _english ? 'QR code refreshed' : '分享二维码已刷新';

  String get memberRemoved => _english ? 'Share member removed' : '已移除分享成员';

  // ---------- 页面骨架 ----------

  String get pageTitle => _english ? 'Share pet' : '分享宠物';

  String get backSemantics => _english ? 'Back to Furball House' : '返回毛球小屋';

  String get loadFailedTitle =>
      _english ? 'Could not load share info' : '分享信息加载失败';

  String get retryLabel => _english ? 'Retry' : '重试';

  // ---------- 分享二维码卡片 ----------

  String qrCardTitle(String petName) =>
      _english ? "$petName's QR code" : '$petName的分享二维码';

  String get qrScanHint =>
      _english ? 'Scan with “Add shared pet” to join' : '对方使用「添加分享宠物」扫描即可加入';

  /// 二维码有效期胶囊（`96.375 × 25`，英文须比中文更短）。
  String get qrValidLabel => _english ? '10 min left' : '10 分钟内有效';

  String get loadingLabel => _english ? 'Loading…' : '加载中…';

  String get refreshingLabel => _english ? 'Refreshing' : '刷新中';

  String get refreshQrLabel => _english ? 'Refresh code' : '刷新二维码';

  String get refreshQrSemantics =>
      _english ? 'Refresh the pet share QR code' : '刷新宠物分享二维码';

  String get savingLabel => _english ? 'Saving' : '保存中';

  String get saveQrLabel => _english ? 'Save QR code' : '保存二维码';

  String get saveQrSemantics =>
      _english ? 'Save the pet share QR code' : '保存宠物分享二维码';

  // ---------- 家人（分享成员）卡片 ----------

  String get membersTitle => _english ? 'Shared with' : '已分享给';

  String get membersHint =>
      _english ? 'These family members help care for this pet' : '这些家人已加入宠物照护';

  /// 人数胶囊（`39 × 28`，英文只用数字，避免超出固定宽度）。
  String membersCount(int total) => _english ? '$total' : '$total 人';

  /// 成员卡的空态：2026-10-27 用户口径「里面的空提示就是还没有人加入分享」。
  String get membersEmptyHint =>
      _english ? 'No one has joined the share yet' : '还没有人加入分享';

  /// 成员没有昵称时的兜底称呼。
  String get memberFallbackName => _english ? 'Family' : '家人';

  /// 成员头像兜底字（昵称为空时展示）。
  String get memberAvatarFallback => _english ? 'F' : '家';

  String get memberJoinedLabel => _english ? 'Joined' : '已加入';

  String memberJoinedAt(int month, int day) =>
      _english ? 'Joined $month/$day' : '$month月$day日加入';

  String memberSubtitle(String joinedLabel) =>
      _english ? 'Family · $joinedLabel' : '家人 · $joinedLabel';

  String memberRemoveSemantics(String name) =>
      _english ? 'Remove $name’s share access' : '移除$name的分享权限';

  /// 移除按钮进行中文案（按钮宽 48，英文取更短的 `Wait`）。
  String get memberRemovingLabel => _english ? 'Wait' : '移除中';

  String get memberRemoveLabel => _english ? 'Remove' : '移除';

  // ---------- 移除确认弹窗 ----------

  String removeDialogTitle(String memberName) =>
      _english ? 'Remove $memberName?' : '移除$memberName？';

  String get removeDialogBody => _english
      ? 'Once removed, they can no longer view or log care for this pet.'
      : '移除后，对方将无法继续查看和记录这只宠物的照护内容。';

  String get removeDialogCancel => _english ? 'Not now' : '再想想';

  String get removeDialogConfirm => _english ? 'Remove' : '确认移除';

  // ---------- 退出分享（「我的宠物」里被分享宠物卡片右侧的删除按钮） ----------

  /// 删除按钮的无障碍标签（按钮本身只有一个图标）。
  String leaveShareSemantics(String petName) =>
      _english ? 'Remove $petName from my pets' : '从我的宠物中删除$petName';

  String leaveDialogTitle(String petName) =>
      _english ? 'Remove $petName?' : '删除$petName？';

  /// 确认弹窗正文：说清「删的只是我这边的看护关系」——这是用户最容易误解的一点
  /// （以为会删掉宠物本身或影响主人）。
  String get leaveDialogBody => _english
      ? 'This pet still belongs to its owner. It will just no longer appear in your pet list.'
      : '宠物仍归原主人所有，删除后它不再出现在你的宠物列表里。';

  String get leaveDialogCancel => _english ? 'Not now' : '再想想';

  String get leaveDialogConfirm => _english ? 'Remove' : '确认删除';

  /// 退出成功提示。
  String get leftShare => _english ? 'Removed from my pets' : '已从我的宠物中删除';

  /// 退出分享失败提示。
  ///
  /// 与 [presentFailure] 同一口径，只把 `notFound` 说得更贴切：在这个场景里它几乎
  /// 只意味着一件事——这条分享已经不在了（重复点击，或对方刚把「我」移除）。
  String presentLeaveFailure(PetShareFailure failure) =>
      failure.kind == PetShareFailureKind.notFound
      ? (_english ? 'This share no longer exists' : '该分享已不存在')
      : presentFailure(failure);

  String presentFailure(PetShareFailure failure) => switch (failure.kind) {
    PetShareFailureKind.cancelled => '',
    PetShareFailureKind.unauthenticated =>
      _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录',
    PetShareFailureKind.permissionDenied =>
      _english ? 'You do not have permission for this pet' : '当前账号无权操作该宠物',
    PetShareFailureKind.notFound =>
      _english ? 'The pet or share member does not exist' : '宠物或分享成员不存在',
    PetShareFailureKind.rateLimited =>
      _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试',
    PetShareFailureKind.timeout =>
      _english ? 'The request timed out. Try again' : '请求超时，请重试',
    PetShareFailureKind.connection =>
      _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试',
    PetShareFailureKind.serviceUnavailable =>
      _english ? 'The service is temporarily unavailable' : '服务暂时不可用，请稍后再试',
    PetShareFailureKind.contract =>
      _english ? 'The service response could not be processed' : '服务响应异常，请稍后再试',
    PetShareFailureKind.unsupportedPlatform =>
      _english
          ? 'This operation is unavailable on the current platform'
          : '当前平台暂不支持此操作',
    PetShareFailureKind.unknown =>
      _english ? 'Something went wrong. Try again' : '操作失败，请稍后再试',
  };
}
