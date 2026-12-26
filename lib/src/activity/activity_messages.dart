import '../config/app_config.dart';

/// 「活动」（活动页 / 地图轨迹 / 轨迹日历弹层 / 活动记录）的用户可见文案。
///
/// 与其余目录同构：按语言切分，全部文案集中在此，页面不散落硬编码（AGENTS §27）。
///
/// 边界：轨迹点、坐标、polyline、`pointId` 这类是**数据**；本目录只收界面文案。
/// 日期口径沿用工程既有英文写法（数字式 `M/D`、`Y/M`），不引 `intl` 的月份名。
final class ActivityMessageCatalog {
  const ActivityMessageCatalog(this.language);

  const ActivityMessageCatalog.chinese() : language = AppLanguage.chinese;

  const ActivityMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _en => language == AppLanguage.english;

  String _t(String zh, String en) => _en ? en : zh;

  // ---------- 地图上的加载 / 空 / 失败提示 ----------

  /// 轨迹加载中的占位提示。
  String get trackLoading => _t('轨迹加载中…', 'Loading track…');

  /// 轨迹加载失败时的标题（明细见 [failureText]）。
  String get trackLoadFailedTitle => _t('轨迹加载失败', 'Could not load the track');

  /// 今日没有任何轨迹点。
  String get todayEmptyTitle => _t('今日暂无轨迹点', 'No track points today');

  String get todayEmptySubtitle =>
      _t('等待手机定位或设备轨迹', 'Waiting for phone location or the device track');

  /// 重试（失败 / 空态按钮）。
  String get retry => _t('重试', 'Retry');

  // ---------- 定位权限引导 ----------

  String get locationServiceOff => _t('定位服务未开启', 'Location services are off');

  String get locationServiceOffBody => _t(
    '为了在地图上显示手机当前位置，请在系统设置中开启定位服务。',
    'Turn on location services in system settings so your phone position can be shown on the map.',
  );

  String get locationPermissionNeeded =>
      _t('需要定位权限', 'Location permission needed');

  String get locationPermissionBody => _t(
    '为了在地图上显示手机当前位置，请允许 App 使用定位权限。',
    'Allow location access so your phone position can be shown on the map.',
  );

  // ---------- 失败明细（按错误分类取） ----------

  String get failureUnauthenticated =>
      _t('登录状态已失效，请重新登录', 'Your session has expired. Sign in again');

  String get failurePermissionDenied =>
      _t('暂无权限查看该宠物的轨迹', 'You cannot view this pet track');

  String get failureNotFound => _t('暂时找不到今日轨迹', 'No track found for today');

  String get failureValidation =>
      _t('日期或分页参数有误', 'Invalid date or paging parameters');

  String get failureConnection =>
      _t('网络连接异常，请稍后重试', 'Network problem. Try again later');

  String get failureServiceUnavailable =>
      _t('服务暂时不可用，请稍后重试', 'The service is temporarily unavailable');

  String get failureUnknown =>
      _t('轨迹加载失败，请重试', 'Could not load the track. Try again');

  // ---------- 轨迹日历弹层 ----------

  String get selectDate => _t('选择日期', 'Select date');

  /// 月份标题：中文 `2026 年 8 月`；英文沿用工程的数字式写法 `2026/8`。
  String monthTitle(int year, int month) =>
      _en ? '$year/$month' : '$year 年 $month 月';

  /// 星期表头（**周日起**，与中文表的 `日一二三四五六` 一一对应）。
  List<String> get weekdays => _en
      ? const <String>['S', 'M', 'T', 'W', 'T', 'F', 'S']
      : const <String>['日', '一', '二', '三', '四', '五', '六'];

  /// 有轨迹的那一天：中文 `12日运动轨迹`。
  String dayTrackLabel(int day) => _en ? 'Track on day $day' : '$day日运动轨迹';

  /// 历史轨迹未开通的那一天：中文 `12日，历史轨迹未开通`。
  String dayLockedLabel(int day) =>
      _en ? 'Day $day, history track not available' : '$day日，历史轨迹未开通';
}
