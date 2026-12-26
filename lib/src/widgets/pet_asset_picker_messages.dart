import '../config/app_config.dart';

/// 相册选材（`pet_asset_picker.dart`）里所有用户可见文案的单一目录。
///
/// 只剩「相册权限被拒」这一档：用户对「照片和视频」选过「不允许」之后，系统不再弹
/// 授权框，相册根本打不开——这时候必须说清原因并给一条「去设置」的路，否则点按钮
/// 毫无反应。
///
/// 「相册只授权了部分内容」那一整套提示与补救引导已按用户口径（2026-10-29）
/// **整段删除**：不再判定部分授权，打开相册就是完整相册。
final class PetAssetPickerMessageCatalog {
  const PetAssetPickerMessageCatalog(this.language);

  const PetAssetPickerMessageCatalog.chinese() : language = AppLanguage.chinese;

  const PetAssetPickerMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  /// 相册权限**被拒**（`denied`）时的说明弹窗标题。
  ///
  /// 这一档与「部分授权」无关：`AssetPicker.pickAssets` 会直接抛 `StateError`，
  /// 相册根本不会打开。以前这条错误冒泡出去，用户点「上传素材，认证勋章」
  /// 没有任何反应，只说得出「权限不对」。
  String get permissionRequiredTitle => _t('需要相册权限', 'Photo access needed');

  /// 被拒弹窗正文：说清去哪里打开、回来之后做什么。
  ///
  /// 2026-11-20 用户口径（逐字）：「需要相册权限的下面的文案太多了」——原来那句还带着
  /// 「再回来点一次『上传素材，认证勋章』才能选了」，入口换一处就不对；现在只留
  /// 「去哪开、回来能选」这一句。
  String get permissionRequiredBody => _t(
    '需要相册权限才能选择照片，请到系统设置中开启。',
    'Album access is needed to pick photos. Turn it on in Settings.',
  );

  /// 被拒弹窗主按钮：直接跳到本 App 的权限页。
  ///
  /// 2026-11-20 用户口径（逐字）：「去设置改为去开启」。
  String get permissionRequiredGoSettings => _t('去开启', 'Open');

  /// 被拒弹窗次按钮：这次先不选素材。
  String get permissionRequiredDismiss => _t('取消', 'Cancel');
}

/// [PetAssetPickerMessageCatalog] 的唯一实例（**中文**，默认语言的代码路径用它）。
const petAssetPickerMessages = PetAssetPickerMessageCatalog.chinese();

/// 英文实例（英文界面的选材文案用它）。
const petAssetPickerMessagesEn = PetAssetPickerMessageCatalog.english();

/// 按语言取相册选材文案。
///
/// 相册选材链路的入口（`album_photo_picker` / `pet_school_evidence_picker`）都在
/// Widget 里，能拿到 `appLanguageProvider`，所以语言是**显式传参**而不是读全局。
PetAssetPickerMessageCatalog petAssetPickerMessagesFor(AppLanguage language) =>
    PetAssetPickerMessageCatalog(language);
