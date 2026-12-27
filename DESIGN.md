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

## 4. 卡片液态玻璃边框

| 名称 | 值 |
| --- | --- |
| 卡面 | `PetColors.surface`（纯白） |
| 外轮廓线 | `1dp`、`PetColors.surfaceBorder` |
| 高光边 `HomeLiquidGlassRim` | `1.4dp`、`PetColors.homePetCardRimHighlight` |
| 内缘厚度带 | `7dp`、`PetHomeLiquidGlass.standard.rimInnerEdge` |
| 四角高光晕 | `4dp`、`PetColors.homePetCardRimCornerBloom` |
| 标准预设 | `PetHomeLiquidGlass.standard` |
| 绘制实现 | `HomeLiquidGlassEdge` |

## 5. 首页宠物舞台

| 名称 | 值 |
| --- | --- |
| 首页宠物舞台卡宽度 | 与首页列表内容区同宽；左右与同列卡片对齐，不设独立限宽 |
| 首页宠物舞台卡高度 | `280dp`、`PetSizes.homePetStageCardHeight` |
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
