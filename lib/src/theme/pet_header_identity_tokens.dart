/// 主页与健康页顶栏的宠物身份区（头像 + 名字 / 性别 / 下拉 / 年龄）。
///
/// 两页共用 `PetHeaderSwitcher`：头像按微信顶栏的紧凑比例控制在 48dp，窄屏自动
/// 收成 [compactAvatarSize]，文案列拿到剩余宽度并允许省略号，不挤压右侧操作按钮。
abstract final class PetHeaderIdentityStyle {
  /// 顶栏内容行高（不含状态栏）；系统字号放大时由组件按文案高度继续撑高。
  static const double height = 64.0;

  /// 常规屏头像外框边长。
  static const double avatarSize = 48.0;

  /// 窄屏头像外框边长。
  static const double compactAvatarSize = 42.0;

  /// 可用宽度低于该值时切到紧凑头像，给名字 / 年龄留出阅读宽度。
  static const double compactWidthThreshold = 176.0;

  /// 设备页顶栏只有「+」一枚操作按钮，设备名通常比宠物名更长；可用宽度低于该值
  /// 时同样切到紧凑头像，保证 320dp 宽度下设备名不被截断。
  static const double deviceCompactWidthThreshold = 256.0;

  static const double avatarRadius = 15.0;
  static const double compactAvatarRadius = 13.0;

  /// 细白边宽度（外框减去该值就是头像图裁切圆角）。
  static const double avatarInset = 3.0;
  static const double compactAvatarInset = 2.5;
  static const double avatarImageRadius = avatarRadius - avatarInset;
  static const double compactAvatarImageRadius =
      compactAvatarRadius - compactAvatarInset;

  /// 头像到身份文案列的间距。
  static const double avatarGap = 10.0;
  static const double compactAvatarGap = 8.0;

  /// 身份块与顶栏上下边至少保留的呼吸位（系统字号放大时行高随内容增长）。
  static const double verticalPadding = 8.0;

  /// 名字行内部：名字 → 性别徽章 → 下拉箭头。
  static const double nameSexGap = 4.0;
  static const double sexChevronGap = 2.0;

  /// 名字行到年龄行的间距。
  static const double nameAgeGap = 2.0;

  static const double sexIconSize = 16.0;
  static const double chevronSize = 14.0;

  /// 头像解码宽度：常规 48dp × 3 倍屏，紧凑档共用同一档，预取键也对齐这一档。
  static const int avatarDecodeWidth = 144;

  /// 健康页右侧「今日」标题在窄屏 / 大字号下让位给宠物身份区。
  static const double healthTitleMinWidth = 320.0;
  static const double healthTitleMaxWidth = 96.0;
}
