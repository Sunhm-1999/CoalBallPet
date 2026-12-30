# 煤球宠物 · 设计规则

## 1. 全局品牌蓝

| 名称 | 值 |
| --- | --- |
| 品牌强调色 | `#4397F7` |
| `PetColors.coral`（同 `PetColors.referenceGradientMid`） | `#4397F7` |

## 2. 圆角

| 名称 | 值 |
| --- | --- |
| 页面圆角基准 | `12dp` |
| 登录页控件 `AuthCleanStyle.controlRadius` | `13.4dp` |

## 3. 控件柔影

| 名称 | 值 |
| --- | --- |
| `AuthCleanStyle.fieldShadow` | `PetColors.controlSoftShadow`、`Offset(0, 4)`、`blurRadius: 18`、`spreadRadius: -2` |
| `PetColors.controlSoftShadow` | `#0F172A`，8% 不透明度 |
| 输入框正常态描边 | 无 |
| 输入框错误态描边 | `PetColors.danger` 细边 |

## 4. 卡片

| 名称 | 值 |
| --- | --- |
| 卡片卡面 | `PetColors.surface`（纯白） |
| 卡片圆角 | `16dp`、`PetRadius.card` |
| 卡片描边 | 无 |
| 卡片阴影 | `PetShadows.card`（`#0F172A`、6% 不透明度、`Offset(0, 4)`、`blurRadius: 12`） |
| 卡片玻璃高光、内缘厚度带、四角高光晕、外轮廓线、顶缘反光 | 无 |
| 卡片样式函数 | `PetCardDecoration.surface()`、`PetCardDecoration.face()`（仅返回 `BoxDecoration`） |
| 卡片实现方式 | 在原卡片容器上直接设置 `decoration`，不新增外层卡片组件 |
| 特殊非白卡片 | 保留原图片、照片、插画或渐变/彩色卡面；只统一 `PetRadius.card` 与 `PetShadows.card`，媒体不内缩 |
| 卡片页面底色 | `PetColors.canvas`（不改） |
| 卡片悬停上浮距离 | `PetMotion.hoverLiftDistance`（4dp） |
| 卡片悬停上浮时长 | `PetMotion.hoverLiftDuration`（200ms） |
| 卡片悬停上浮缓动 | `PetMotion.hoverLiftCurve`（`cubic-bezier(0.33, 1, 0.68, 1)`） |
| 卡片悬停浮起阴影 | `PetShadows.hoverLift`（`#0F172A` 15%、`Offset(0, 12)`、`blurRadius: 20`、`spreadRadius: -8`；`#0F172A` 10%、`Offset(0, 4)`、`blurRadius: 6`、`spreadRadius: -4`） |

## 5. 首页宠物舞台

| 名称 | 值 |
| --- | --- |
| 首页宠物舞台卡宽度 | 与首页列表内容区同宽；左右与同列卡片对齐，不设独立限宽 |
| 首页宠物舞台卡高度 | `280dp`、`PetSizes.homePetStageCardHeight` |
| 首页宠物舞台卡圆角 | `16dp`、`PetRadius.card` |
| 首页宠物舞台卡比例 | 不固定宽高比，宽度随首页列表内容区变化 |

## 6. 底部导航

| 名称 | 值 |
| --- | --- |
| 悬浮底栏圆角 | `24dp`、`PetSizes.bottomNavigationFloatingRadius` |
| 悬浮底栏左右缩进 | `16dp`、`PetSizes.bottomNavigationFloatingHorizontalInset` |
| 悬浮底栏底部悬空 | `4dp`、`PetSizes.bottomNavigationFloatingBottomInset` |
| 悬浮底栏安全区以上总高 | `69dp`、`PetSizes.bottomNavigationFloatingExtent` |
| 悬浮底栏落影 | `PetShadows.bottomNavigationFloating` |
| 主 Tab 悬浮底栏内容区上下留白 | `14dp` |
| 悬浮底栏选中图标圆底 | `44dp`、`PetSizes.bottomNavigationSelectedBadgeSize` |
| 悬浮底栏选中图标圆底描边 | `2.5dp`、`PetSizes.bottomNavigationSelectedBadgeRingWidth`、`PetColors.surface` |
| 悬浮底栏选中图标圆底填色 | `PetColors.navLabelActive` |
| 悬浮底栏选中图标前景 | `PetColors.onCoral` |
| 悬浮底栏选中图标圆底落影 | `PetShadows.xs` |
| 悬浮底栏选中图标上跃位移 | `16dp`、`PetMotion.tabIconHopDistance` |
| 悬浮底栏选中图标上跃弹簧 | `PetMotion.tabIconHopMass`、`PetMotion.tabIconHopStiffness`、`PetMotion.tabIconHopDampingRatio` |

## 7. 全局文本与控件色

| 名称 | 值 |
| --- | --- |
| 辅助文字 | `#8A8F98` |
| 白色主要文字 | `#F7F8F8` |
| 黑色主要文字 | `#1D1D1F` |
| 按钮未选中状态颜色 | `#BFD9FF` |
| 样板底色 | `#F5F5F7` |

## 8. 按钮点击动画

| 名称 | 值 |
| --- | --- |
| 适用按钮 | 完成、提交、确定等主操作按钮 |
| 反馈档位 | `PetPressFeedback.pressBounce` |
| 按下缩放 | `0.95`、`PetPressFeedbackSpec.scale` |
| 按下时长与缓动 | `90ms`、`ease-out` |
| 松手时长 | `320ms`、`PetPressFeedbackSpec.releaseDuration` |
| 松手缓动 | `cubic-bezier(0.34, 1.56, 0.64, 1)`、`PetPressFeedbackSpec.releaseCurve` |
| 触控响应 | 指针按下即时触发 |
| 减少动态 | 不缩放，按下亮度 `0.92`、`PetPressFeedbackSpec.dimBrightness` |
| 实现组件 | `PetPressable`、`PetPrimaryActionButton` |
| 内容与布局 | 保持原内容与布局，默认态直接可见 |
| loading 态 | 保留按压根节点，回弹播完，禁止新点击 |

## 9. 文字层级（Android 字号限制）

| 名称 | 值 |
| --- | --- |
| 页面主标题 `PetTextSize.page` | `22sp`、`w700`、行高 `1.2` |
| 顶栏标题 `PetTextSize.pageTitle` | `18sp`、`w700`、行高 `1.2` |
| 分区标题 `PetTextSize.section` | `16sp`、`w600`、行高 `1.35` |
| 卡片标题 `PetTextSize.cardTitle` | `15sp`、`w600`、行高 `1.35` |
| 正文强调 `PetTextSize.bodyLarge` | `16sp`、`w500`、行高 `1.5` |
| 正文 `PetTextSize.body` | `14sp`、`w400`、行高 `1.5` |
| 标签 `PetTextSize.label` | `12sp`、`w500`、行高 `1.2` |
| 按钮 `PetTextSize.button` | `14sp`、`w700`、行高 `1.2` |
| 辅助文本 `PetTextSize.caption` | `12sp`、`w400`、行高 `1.5` |
| 角标 `PetTextSize.micro` | `10sp`、`w500`、行高 `1.2` |
| 欢迎页主视觉 `PetTextSize.display` | `28sp`、`w700`、行高 `1.2` |
| 整页结果主字 `PetTextSize.resultHero` | `36sp`、`w700`、行高 `1.2` |
| 超大数值 `PetTextSize.numberHero` | `32sp`、`w700`、行高 `1.0` |
| 大数值 `PetTextSize.numberLarge` | `24sp`、`w700`、行高 `1.0` |
| 中数值 `PetTextSize.number` | `20sp`、`w700`、行高 `1.0` |
| 小数值 `PetTextSize.numberSmall` | `16sp`、`w700`、行高 `1.0` |
| 字号下限 `PetTextLimits.min` | `10sp` |
| 正文最小字号 `PetTextLimits.bodyMin` | `12sp` |
| 正文最大字号 `PetTextLimits.bodyMax` | `16sp` |
| 页面标题上限 `PetTextLimits.pageTitleMax` | `22sp` |
| 常规数值上限 `PetTextLimits.numberMax` | `32sp` |
| 全 App 字号上限 `PetTextLimits.max` | `36sp`、仅整页结果主字 |
| 全局文字倍率 `PetType.appScale` | `1.0`、仅保留系统 `TextScaler` |

## 10. 图标与图片尺寸限制

| 名称 | 值 |
| --- | --- |
| 行内图标 `PetIconSize.inline` | `16dp` |
| 小图标 `PetIconSize.small` | `20dp` |
| 标准图标 `PetIconSize.base` | `24dp` |
| 大图标 `PetIconSize.large` | `28dp` |
| 强调图标 `PetIconSize.hero` | `32dp` |
| 图标最小尺寸 `PetIconLimits.min` | `14dp` |
| 图标最大尺寸 `PetIconLimits.max` | `32dp` |
| 默认图标尺寸 `PetIconLimits.defaultSize` | `24dp` |
| 小头像 `PetImageSize.avatarSmall` | `32dp` |
| 头像 `PetImageSize.avatar` | `40dp` |
| 大头像 `PetImageSize.avatarLarge` | `48dp` |
| 列表缩略图 `PetImageSize.thumbnail` | `56dp` |
| 卡片图 `PetImageSize.card` | `72dp` |
| 插画 / 空态图 `PetImageSize.illustration` | `96dp` |
| 横幅主图 `PetImageSize.hero` | `240dp` |
| 行内图片上限 `PetImageLimits.inlineMax` | `96dp` |
| 插画 / 主图上限 `PetImageLimits.illustrationMax` | `240dp` |
| 内容图宽度上限 `PetImageLimits.maxWidthFactor` | `0.86` |
