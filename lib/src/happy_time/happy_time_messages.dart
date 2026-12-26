import '../config/app_config.dart';

/// 快乐时光 V1 的中英文案。
///
/// 私人回忆库只保留“选择、配文、保存、回看”相关说法；旧的自动制作、BGM 与模板
/// 文案随流程一并删除，避免死入口重新出现。
final class HappyTimeMessageCatalog {
  const HappyTimeMessageCatalog(this.language);

  const HappyTimeMessageCatalog.chinese() : language = AppLanguage.chinese;

  const HappyTimeMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  int get memoryCaptionMaxLength => 200;

  String get pageTitle => _english ? 'Happy Time' : '快乐时光';

  String get backLabel => _english ? 'Back to Furball House' : '返回毛球小屋';

  String get retryLabel => _english ? 'Retry' : '重试';

  String get cancelLabel => _english ? 'Cancel' : '取消';

  String get saveLabel => _english ? 'Save' : '保存';

  String get deleteAction => _english ? 'Delete' : '删除';

  String get editCaptionAction => _english ? 'Edit text' : '编辑文字';

  String get moreActionsLabel => _english ? 'More actions' : '更多操作';

  // ---------------------------------------------------------------- 时间流

  String get addMemoryLabel => _english ? 'Keep a moment' : '记下这一刻';

  String get addMemorySemantics => _english
      ? 'Keep a moment: choose a photo or video and save it to Happy Time'
      : '记下这一刻：选择照片或视频保存到快乐时光';

  String get privateBadge => _english ? 'Only you' : '仅自己可见';

  String get privateBadgeSemantics =>
      _english ? 'Private memories. Only you can see them.' : '私人回忆，仅自己可见';

  String get memoriesEmptyTitle =>
      _english ? 'No happy moments yet' : '还没有快乐时光';

  String get memoriesEmptyHint => _english
      ? 'Choose a photo or clip from camera playback and keep the moment here.'
      : '在摄像头回放里，选一张照片或一段视频，把喜欢的瞬间留在这里。';

  String get memoriesFilteredEmptyTitle =>
      _english ? 'No memories on this day' : '这一天还没有回忆';

  String get memoriesFilteredEmptyHint => _english
      ? 'Choose another day, or show all memories.'
      : '换个日期看看，或查看全部回忆。';

  String get memoriesLoadErrorTitle =>
      _english ? 'Could not open your memories' : '快乐时光没有打开';

  String get memoriesLoadErrorHint =>
      _english ? 'Tap to try again.' : '点一下再试一次。';

  String get legacyLoadFailedBanner =>
      _english ? 'Earlier videos did not load' : '以前的成片暂时没加载出来';

  String get legacyEntryLabel => _english ? 'Earlier video' : '以前的成片';

  String get legacyAuthorName => _english ? 'Happy Time' : '快乐时光';

  String get calendarTitle => _english ? 'Pick a date' : '选择日期';

  String get calendarCloseLabel => _english ? 'Close date picker' : '关闭日期选择器';

  String calendarMonthTitle(int year, int month) =>
      _english ? '$year/$month' : '$year 年 $month 月';

  String dateCellLabel(int month, int day) =>
      _english ? '$month/$day' : '$month月$day日';

  List<String> get weekdays => _english
      ? const <String>['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
      : const <String>['日', '一', '二', '三', '四', '五', '六'];

  String get calendarFilterAll => _english ? 'All memories' : '全部回忆';

  String calendarFilterDate(DateTime date, DateTime now) {
    if (date.year != now.year) {
      return _english
          ? '${_monthName(date.month)} ${date.day}, ${date.year}'
          : '${date.year}年${date.month}月${date.day}日';
    }
    return _english
        ? '${_monthName(date.month)} ${date.day}'
        : '${date.month}月${date.day}日';
  }

  String get calendarFilterSemantics =>
      _english ? 'Filter memories by date' : '按日期筛选快乐时光';

  String get clearDateFilterLabel => _english ? 'Show all' : '查看全部';

  /// 时间流里的发生时间：今天 / 昨天 / 同年月日 / 跨年日期。
  String momentTimeLabel(DateTime occurredAt, DateTime now) {
    final date = occurredAt.toLocal();
    final current = now.toLocal();
    final hourMinute = '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime(current.year, current.month, current.day);
    final distance = today.difference(day).inDays;
    if (distance == 0) {
      return _english ? 'Today $hourMinute' : '今天 $hourMinute';
    }
    if (distance == 1) {
      return _english ? 'Yesterday $hourMinute' : '昨天 $hourMinute';
    }
    if (date.year == current.year) {
      return _english
          ? '${_monthName(date.month)} ${date.day}, $hourMinute'
          : '${date.month}月${date.day}日 $hourMinute';
    }
    return _english
        ? '${_monthName(date.month)} ${date.day}, ${date.year}, $hourMinute'
        : '${date.year}年${date.month}月${date.day}日 $hourMinute';
  }

  String fromDeviceLabel(String deviceName) =>
      _english ? 'From $deviceName' : '来自$deviceName';

  String videoOpenSemantics([String author = '']) {
    if (author.trim().isEmpty) {
      return _english ? 'Play video' : '播放视频';
    }
    return _english ? 'Play ${author.trim()}’s video' : '播放${author.trim()}的视频';
  }

  String mediaOpenSemantics(String author, int index, int total) => _english
      ? 'Open $author’s photo $index of $total'
      : '查看$author的第$index张照片，共$total张';

  // ---------------------------------------------------------------- 添加素材

  String get sourcePickerTitle => _english ? 'Add a memory' : '添加回忆';

  String get cloudSourceNote => _english
      ? 'Device recordings stay for at most 7 days. What you choose is copied here.'
      : '设备原始画面最多保留 7 天，选中的内容会在这里独立保存。';

  String get sourceCloudEmptyTitle =>
      _english ? 'No cloud clips yet' : '还没有可保存的云回看视频';

  String get sourceCloudEmptyHint => _english
      ? 'Cloud clips will appear here after your camera records them.'
      : '摄像头产生云回看视频后，会出现在这里。';

  String get sourceLoadFailedTitle =>
      _english ? 'Could not load media' : '媒体没有加载出来';

  String get sourceLoadFailedHint =>
      _english ? 'Check your connection and try again.' : '检查网络后再试一次。';

  String get selectedVideoLabel => _english ? '1 video selected' : '已选 1 段视频';

  String selectedPhotosLabel(int count) =>
      _english ? '$count photos selected' : '已选 $count 张照片';

  String get photoSelectionLimitToast => _english
      ? 'You can choose up to 9 photos for one memory'
      : '一条回忆最多选 9 张照片';

  String get noPetsToast =>
      _english ? 'Add a pet before keeping a moment' : '先添加一只宠物，再留下回忆';

  String get noMediaToast =>
      _english ? 'Nothing in this moment can be saved right now' : '这个画面暂时无法保存';

  String get nextStepLabel => _english ? 'Next' : '下一步';

  String get sourceKindPhoto => _english ? 'Photo' : '照片';

  String get sourceKindVideo => _english ? 'Video' : '视频';

  // ---------------------------------------------------------------- 配文与保存

  String get editCaptionTitle => _english ? 'Edit text' : '编辑文字';

  String get captionFieldLabel => _english ? 'Moment text' : '这一刻的文字';

  String get captionOptionalLabel => _english ? 'Optional' : '可不填';

  String get captionHint =>
      _english ? 'Say a little about this moment…' : '写一句这一刻…';

  String get petPickerLabel => _english ? 'Whose moment is this?' : '这是谁的回忆？';

  String get saveMomentLabel => _english ? 'Save to Happy Time' : '保存到快乐时光';

  String get savingLabel => _english ? 'Saving…' : '正在保存…';

  String get savedToast => _english
      ? 'Saved to Happy Time — it stays even after the original clip expires'
      : '已存入快乐时光，原录像过期也不受影响';

  String get saveFailedToast =>
      _english ? 'Could not save. Please try again.' : '保存失败，请稍后再试';

  String get captionSavedToast => _english ? 'Text updated' : '文字已更新';

  String get captionSaveFailedToast =>
      _english ? 'Could not save. Please try again.' : '文字保存失败，请稍后再试';

  String get deleteConfirmTitle => _english ? 'Delete this memory?' : '删除这条回忆？';

  String get deleteConfirmMessage => _english
      ? 'Its photo or video will also be removed from Happy Time. This cannot be undone.'
      : '照片或视频也会从快乐时光中移除，删除后无法恢复。';

  String get deletedToast => _english ? 'Memory deleted' : '已删除这条回忆';

  String get deleteFailedToast =>
      _english ? 'Could not delete. Please try again.' : '删除失败，请稍后再试';

  // ---------------------------------------------------------------- 查看

  String get viewerCloseLabel => _english ? 'Close viewer' : '关闭播放页';

  String viewerCounter(int current, int total) => '$current / $total';

  String get videoUnavailableLabel =>
      _english ? 'This video cannot be played right now' : '这段视频暂时无法播放';

  String get muteLabel => _english ? 'Mute' : '静音';

  String get unmuteLabel => _english ? 'Unmute' : '开启声音';

  // ---------------------------------------------------------------- 数据层文案

  String get fallbackClipTitle => _english ? 'Clip' : '素材片段';

  String get fallbackVideoTitle => '快乐时光视频';

  String secondsLabel(int seconds) => _english ? '${seconds}s' : '$seconds 秒';

  String get emptyDurationLabel => _english ? '0s' : '0 秒';

  String todayTimeLabel(String hhmm) => _english ? 'Today $hhmm' : '今天 $hhmm';

  String monthDayLabel(int month, int day) =>
      _english ? '$month/$day' : '$month月$day日';

  String previewClipTitle(int index) =>
      _english ? 'Online clip $index' : '线上素材 $index';

  String previewClipMeta(int index) =>
      _english ? 'Online clip · dog$index.mp4' : '线上素材 · dog$index.mp4';

  String _monthName(int month) {
    const names = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month - 1];
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
