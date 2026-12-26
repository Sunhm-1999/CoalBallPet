import 'package:flutter/widgets.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../config/app_config.dart';
import '../config/app_log.dart';
import '../theme/pet_tokens.dart';
import 'pet_asset_picker_messages.dart';
import 'pet_notice_board_card.dart';

/// 全 App 相册选材的统一入口配置（拍照建档 / 学业举证 / 动作学习共用）。
///
/// 先前这两处各自写一份 `AssetPickerConfig` 字面量
/// （`camera/album_photo_picker.dart`、`pet_room/pet_school_evidence_picker.dart`），
/// 主题色与文案口径容易漂移；这里收敛成一份，并固定两条口径：
///
/// 1. **受限授权不再挡整屏遮罩**：Android 14+ 用户选「仅选择照片和视频」、
///    iOS 用户选「有限访问」时，`photo_manager` 返回 `PermissionState.limited`，
///    而 `wechat_assets_picker` 默认的 `limitedPermissionOverlayPredicate` 恰好是
///    `state == limited`，于是相册被一屏「无法访问所有资源 / 前往系统设置 /
///    继续以受限权限访问」盖住（真机 Xiaomi 25060RK16C · Android 16 实测：
///    `READ_MEDIA_VISUAL_USER_SELECTED=granted` 且 `READ_MEDIA_VIDEO=denied`）。
///    只授权部分素材不是错误状态：用户应当直接进相册挑已经授权的素材，
///    要不要开放更多由相册底部那条「建议允许访问所有资源」提示条自行决定
///    （点它走 `PhotoManager.openSetting`）。所以这里恒为 false，任何权限状态
///    都不再展示该遮罩。
/// 2. **文案固定简体中文**：不传 `textDelegate` 时选择器按
///    `Localizations.maybeLocaleOf(context)` 取语言，而本 App 的 `MaterialApp`
///    没有配置本地化（见 `lib/src/app.dart`），locale 会被解析成 `en`，
///    相册与上面那条提示条都会变成英文。包内基类 [AssetPickerTextDelegate]
///    本身就是简体中文（`languageCode == 'zh'`、`scriptCode == 'Hans'`），
///    显式传入即可锁死语言。
/// 相册名本地化：`photo_manager` 安卓端把「全部」相册**硬编码**为英文 `Recent`
/// （`PhotoManager.kt` 的 `ALL_ALBUM_NAME = "Recent"`），系统相册名还可能是
/// `Camera` / `Screenshots` 等英文；这里统一改成当前语言的口径，
/// 未收录的名字原样返回（系统/用户自建的相册名是数据，不翻译）。
String petAssetPickerPathName(
  AssetPathEntity path, {
  AppLanguage language = AppLanguage.chinese,
}) {
  final english = language == AppLanguage.english;
  if (path.isAll) return english ? 'All Photos' : '全部照片';
  final localized = switch (path.name) {
    'Recent' || 'All' => english ? 'All Photos' : '全部照片',
    'Camera' => english ? 'Camera' : '相机',
    'Screenshot' || 'Screenshots' => english ? 'Screenshots' : '截屏',
    'Download' || 'Downloads' => english ? 'Downloads' : '下载',
    'Pictures' => english ? 'Pictures' : '图片',
    'Movies' || 'Videos' => english ? 'Videos' : '视频',
    _ => null,
  };
  return localized ?? path.name;
}

AssetPickerConfig petAssetPickerConfig({
  required int maxAssets,
  RequestType requestType = RequestType.common,
  AssetSelectPredicate<AssetEntity>? selectPredicate,
  bool enableLivePhoto = true,
  AppLanguage language = AppLanguage.chinese,
}) {
  return AssetPickerConfig(
    maxAssets: maxAssets,
    requestType: requestType,
    // 只传 themeColor（包内断言 pickerTheme 与 themeColor 互斥），沿用品牌珊瑚色。
    themeColor: PetColors.coral,
    textDelegate: petAssetPickerTextDelegateFor(language),
    pathNameBuilder: (path) => petAssetPickerPathName(path, language: language),
    selectPredicate: selectPredicate,
    enableLivePhoto: enableLivePhoto,
    limitedPermissionOverlayPredicate: petAssetPickerLimitedOverlayPredicate,
  );
}

/// 选择器文案：**跟随 App 语言**锁死中文 / 英文。
///
/// 包内基类 [AssetPickerTextDelegate] 本身就是简体中文（`languageCode == 'zh'`、
/// `scriptCode == 'Hans'`），英文对应 [EnglishAssetPickerTextDelegate]；不传
/// `textDelegate` 时选择器会按 `Localizations.maybeLocaleOf(context)` 猜语言，
/// 与本 App 的 `FURBALL_LANGUAGE` 口径可能不一致（例如系统英文 + App 中文），
/// 所以这里**显式**按 App 语言选一个，锁死两者一致。
///
/// 文案全部沿用包内默认——用户口径 2026-10-29：「相册只授权了部分内容」那套
/// 提示与补救引导整个删掉，打开相册就是完整相册，不再做「部分授权」的判定。
AssetPickerTextDelegate petAssetPickerTextDelegateFor(AppLanguage language) =>
    language == AppLanguage.english
    ? const EnglishAssetPickerTextDelegate()
    : const AssetPickerTextDelegate();

/// 任何权限状态下都**不挡整屏遮罩**：相册直接打开，能选到哪些素材由系统给的
/// 权限决定，不再用一屏「无法访问所有资源 / 前往系统设置」把相册盖住。
bool petAssetPickerLimitedOverlayPredicate(PermissionState _) => false;

/// 全 App 相册选材的**唯一调用入口**：先把相册权限要到手，再打开相册。
///
/// 用户口径（2026-10-29，逐字）：「预期应该就默认就是全部相册，没有部分授权这种
/// 判定和限制……打开就是全部的完整的相册就可以了。不要做这种额外的逻辑。」
/// 所以这里**不再做「部分授权」那一套判定**（不探测 limited、不弹补救引导、
/// 不关掉重开相册），只做三件事：
///
/// 1. 打开相册前**一次**把本次入口需要的那几类一起申请（照片 + 视频同一个
///    系统授权框）：系统授权框只在**还没授权**时出现，已经授权就直接进相册；
/// 2. 授权结果只记日志，**不弹任何自定义说明**：能选到哪一类素材由系统授权决定，
///    相册照常打开、标题照旧（用户口径 2026-10-29：「这种弹窗完全不对，可以直接
///    删除」）；
/// 3. 权限被拒（`StateError`）时给一条「去设置」的说明，不再点了没反应。
///
/// 相册自己「是否已授权」的判定仍按**图片**这一档（见
/// [petAssetPickerPermissionOption]）：照片与视频已在第 1 步一起要到手。
///
/// 返回 null 表示用户取消、或权限没补齐；返回值非空即用户选中的素材。
Future<List<AssetEntity>?> pickPetAlbumAssets(
  BuildContext context, {
  required AssetPickerConfig pickerConfig,
  required RequestType requestType,
  AppLanguage language = AppLanguage.chinese,
}) async {
  await petAssetPickerRequestAccess(requestType);
  // 申请权限是异步的：页面已经下去就不再拉相册（也满足
  // `use_build_context_synchronously`）。
  if (!context.mounted) return null;

  List<AssetEntity>? assets;
  // 包内 `permissionCheck` 只在 authorized / limited 放行，`denied` 时会抛
  // `StateError`——这是「点了上传素材没反应」的唯一来源；其它异常照旧冒泡，
  // 不在这里冒充权限问题。
  var permissionDenied = false;
  try {
    assets = await AssetPicker.pickAssets(
      context,
      pickerConfig: pickerConfig,
      permissionRequestOption: petAssetPickerPermissionOption(requestType),
    );
  } on StateError {
    permissionDenied = true;
  }

  if (permissionDenied) {
    // 用户拒绝过、系统不再弹授权框：给一条能一键去系统设置的路。
    appLog('Pet album picker: permission denied, guiding to settings');
    if (context.mounted) {
      await showPetAlbumPermissionGuide(context, language: language);
    }
    return null;
  }
  return assets;
}

/// 相册权限的申请口径：**本次入口真正需要的那一类**（照片 / 视频 / 音频）。
///
/// 与 [petAssetPickerPermissionOption] 的区别：这个口径用来**申请**权限
/// （系统弹窗按它来），[petAssetPickerRequestAccess] 会给入口需要的每一类各建
/// 一份、分别申请；相册页自己「是否已授权」的判定则用
/// [petAssetPickerPermissionOption]（按图片）。
PermissionRequestOption petAssetPickerRequestOption(RequestType requestType) {
  return PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: requestType,
      mediaLocation: false,
    ),
  );
}

/// 相册页**自己判定「已授权」**用的口径：图片一路按图片、纯视频一路按视频。
///
/// 混合选材（`RequestType.common`）这里**只按图片**判：图片已经放开就把相册当
/// 「已授权」打开，标题就是「全部照片」、也不会挂「只授权了部分内容」的提示条。
/// 视频权限缺失只影响视频那一类素材能不能选到，不再让整本相册显示成受限。
PermissionRequestOption petAssetPickerPermissionOption(
  RequestType requestType,
) {
  final scoped = requestType == RequestType.video
      ? RequestType.video
      : RequestType.image;
  return PermissionRequestOption(
    androidPermission: AndroidPermission(type: scoped, mediaLocation: false),
  );
}

/// 进相册前把权限要到手：**一次把本次入口需要的那几类一起申请**（照片 + 视频）。
///
/// 为什么必须一次申请、**不能拆成「先照片、再视频」两次**（2026-10-29 真机录屏
/// + `dumpsys package` 实锤）：
/// 系统授权框虽然按组呈现（标题就是「照片和视频」、按钮是「允许访问全部」），
/// 但系统**只授予本次请求里带上的那几项**。拆成两次时，第一次只带照片，用户点
/// 「允许访问全部」也只放开了照片；第二次视频申请又会被 `photo_manager` 当成
/// 「已经部分授权、够用了」而静默跳过（`PermissionDelegate34.havePermissions`
/// 把「部分授权」当作满足任一视觉类请求）——结果就是相册里永远没有视频，用户
/// 明明点了「允许访问全部」。一次带上照片 + 视频，那一次点击才会两类一起放开。
///
/// 已经 `authorized` 的直接进相册、一次框都不弹；`limited`（部分授权）/ `denied`
/// 都再申请一次——系统只在还能弹框时弹，弹不出来就静默返回，接着由相册自己兜底。
/// 申请结果不弹任何自定义说明，只记一条日志（用户口径：这种弹窗直接删掉）。
Future<void> petAssetPickerRequestAccess(RequestType requestType) async {
  final option = petAssetPickerRequestOption(requestType);
  try {
    final state = await PhotoManager.getPermissionState(requestOption: option);
    if (state == PermissionState.authorized) return;
    final after = await PhotoManager.requestPermissionExtend(
      requestOption: option,
    );
    if (after != PermissionState.authorized) {
      // 用户只给了部分（或拒绝）：相册照常打开，能选到哪类素材由系统决定。
      appLog('Pet album permission not complete: $after ($requestType)');
    }
  } on Object catch (error) {
    // 权限查询 / 申请不可用（桌面端、测试环境、插件缺失）时不拦截：
    // 继续走原来的相册链路，由 `pickAssets` 自己兜底。
    appLog('Pet album permission request failed: $error');
  }
}

/// 相册权限被拒时的说明弹窗：一键跳到本应用的系统设置页。
///
/// 为什么只能「去设置」：用户对「照片和视频」选过「不允许」以后，Android 在连续
/// 拒绝后**不再弹**系统授权框（系统行为，App 无法强制召回），iOS 同理。把用户
/// 晾在「点了没反应」上体验最差，所以这里把原因说清楚并给直达入口。
Future<void> showPetAlbumPermissionGuide(
  BuildContext context, {
  AppLanguage language = AppLanguage.chinese,
}) async {
  final messages = petAssetPickerMessagesFor(language);
  // 2026-11-20 用户口径（附素材）：「点相册弹出的那条提示框那么丑，改为使用这一个提示
  // 卡片」——确认框换成「哭泣萌宠探头 + 白色告示牌」那张贴纸，标题 / 正文 / 两枚按钮
  // 落在牌面里；点遮罩等同取消。
  final goSettings = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: messages.permissionRequiredTitle,
    barrierColor: const Color(0x66000000),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, _) => PetNoticeBoardCard(
      title: messages.permissionRequiredTitle,
      message: messages.permissionRequiredBody,
      cancelLabel: messages.permissionRequiredDismiss,
      confirmLabel: messages.permissionRequiredGoSettings,
      onCancel: () => Navigator.of(dialogContext).pop(false),
      onConfirm: () => Navigator.of(dialogContext).pop(true),
    ),
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    ),
  );
  if (goSettings != true) return;
  try {
    await PhotoManager.openSetting();
  } on Object {
    // 拉不起系统设置时不再叠一条提示：用户仍可从系统设置自己进去。
  }
}
