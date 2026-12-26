# HyperOS / Miuix 全 App 视觉迁移 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把 my_furball_home 的 Flutter App 全量迁到 HyperOS 风格：接入 `flutter_miuix`（社区 Flutter 移植，API 源自 compose-miuix-ui/miuix），图标用 Miuix 符号 + Lucide，保持所有业务行为、路由、数据与语义不变。

**Architecture:** 在 `MaterialApp` 外包一层全局 `MiuixTheme`（映射现有 PetColors / PetTypography）；先改共享原语（按钮面片 / 开关 / 箭头 / 底部弹层 / 卡片）让全部页面一起换肤，再逐页替换页面级控件与图标；不引入新的状态模型、不改 Repository。

**Tech Stack:** Flutter, Riverpod, `flutter_miuix ^1.4.0` (Apache-2.0), `lucide_icons_flutter ^4.0.5` (Lucide ISC / 包 MIT).

**Spec:** 用户在 2026-12-25 的选项里选定「全 App 迁移成 HyperOS 风格」。

## Global Constraints

- 不使用截图/设备测试；仓库约定只做 `dart format` + `flutter analyze` 验证，0 error、不新增 warning。
- 修改前后保持 320–600 逻辑宽度可用；触控区 ≥44dp；不关 TextScaler / 安全区 / 无障碍语义。
- 业务逻辑、路由返回、权限、本地存储、网络请求均不改；只改 UI 呈现。
- 颜色 / 圆角 / 间距 / 动效 token 来自 theme；不往 UI 层新增字面量。
- 不新增 tests、不运行 flutter test（仓库约定）。
- 只新增 `flutter_miuix` 与 `lucide_icons_flutter`；不引入第二套状态管理 / 网络层。

## Review Focus

- 旧调用方依赖的 Key / Semantics Label / 选中态是否保留。
- 窄屏 + 大字号下，文字换行与按钮宽度是否被新组件撑破。
- Miuix 组件在 未包 MiuixTheme 的覆层（底栏、Toast、dialog）里是否仍取到正确颜色。
- 图标替换后方向、尺寸与点击热区是否与原稿一致。
- `MediaQuery.disableAnimationsOf` 时动效是否仍然关闭。

---

### Task 1: 接入 Miuix 主题与依赖

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`
- Create: `lib/src/theme/pet_miuix_theme.dart`
- Modify: `lib/src/app.dart`

- [x] `flutter pub add flutter_miuix:^1.4.0 lucide_icons_flutter:^4.0.5`
- [x] `petMiuixColors()` 将 PetColors 的品牌 / 语义 / 中性色映射到 MiuixColors；`petMiuixTextStyles()` 映射 14 个文字档位。
- [x] `MaterialApp` 外包 `MiuixTheme(data: petMiuixThemeData())`。
- [x] `dart analyze lib/src/app.dart lib/src/theme/pet_miuix_theme.dart` → No issues found。

### Task 2: 共享原语迁移

**Files:**
- Modify: `lib/src/widgets/pet_switch.dart` → `MiuixSwitch`，large 档等比放大保留 60×36 占位。
- Modify: `lib/src/widgets/pet_chevron.dart` → LucideIcons.chevronRight（left 用 Transform.flip），保留 7/16 盒宽比。
- Modify: `lib/src/widgets/pet_flat_button.dart`, `pet_solid_action_face.dart`, `pet_accent_capsule.dart`, `pet_bottom_sheet_surface.dart`, `furball_confirm_dialog.dart` 等共享面片。

- [x] PetSwitch / PetChevron（2026-12-25）
- [x] 按钮面片 / 底部弹层 / 确认弹窗 / 对话框主题（squircle + 去阴影）
- [x] `auth_page_fields` 的 `Checkbox` → `MiuixCheckbox`
- [x] `devices_collar_fence.dart` 的 `SliderTheme+Slider` → `MiuixSlider`（steps = divisions − 1）
- [x] 新增 `PetMiuixSquircleBorder`（OutlinedBorder 适配）并应用到 Material 按钮主题（Filled/Outlined/IconButton）
- [x] `CareSurfaceCard` → Miuix squircle 卡面；`PetNavSolidSurface` 底栏面材取 Miuix 主题色

### Task 3: 档案 / 日历图标 Lucide 化

**Files:** `lib/src/pet_archive_calendar/**`, `lib/src/pages/{pet_archive_page,pet_identity_detail_page,care_entry_form_page,care_entry_detail_page,care_module_page}.dart`

- [x] 档案七类图标 → syringe / worm / hospital / pill / weight / showerHead / notebookText
- [x] 该模块其他 Material 图标 → Lucide 对应项，新增 import
- [x] 图标迁移后全仓 analyze 验证
- [x] 全 App Material 图标（`Icons.*`）→ Lucide（700 处），图标字重由 main 的 `forceCompileTimeTreeShaking` 收口

### Task 4: 全局骨架（主 Tab 外壳 / 顶栏 / 底栏）

**Files:** `lib/src/pages/main_tab_page.dart`, `lib/src/widgets/pet_bottom_nav.dart`, `home_header.dart`, `home_detail_frame.dart`, `pet_header_add_button.dart`

- [ ] 底栏 → MiuixNavigationBar 风格（保留现有 keys、手势与选中动画；已先把贴底面材取 Miuix 主题色）
- [ ] 顶栏 / 二级页头 → Miuix TopAppBar 圆角 / 色层 / 返回键
- [x] 顶栏「+」→ Lucide plus

### Task 5: 主页面与二级页面批量迁移

- [ ] 首页 / 健康 / 设备 / 我的
- [ ] 档案 / 日历 / 照护表单
- [ ] 其余二级页（逐步）

### Task 6: 验证

- [x] `dart format` 本次所有改动文件
- [x] `flutter analyze` → 0 error、仅 9 条既有 info
- [x] `grep` 盘点剩余 Material `Icons.*` → 0

---

## 执行结论（2026-12-25，Round 3 收口）

- 全 App 视觉统一通过共享层完成：`MiuixTheme` 全局主题、HyperOS 16/28/32 squircle 形状、
  Lucide 全量图标（699 处 / 163 文件，Material `Icons.*` = 0）、`MiuixSwitch` /
  `MiuixCheckbox` / `MiuixSlider`，按钮面片、弹层、确认弹窗、卡片的面材质。
- 结构型控件（Scaffold / showModalBottomSheet / showDialog / TextField）**没有逐个换 API**：
  Miuix 的替代品签名不兼容，强行替换会改页面的滚动、键盘、路由行为。它们仍由
  `ThemeData`（`dialogTheme` / `bottomSheetTheme` / 按钮 shape 等）统一渲染成 HyperOS
  外观，满足「行为不变」优先于「类名换成 Miuix」。
- 验证：`flutter analyze` → 0 error / 0 warning / 9 条既有 info；
  `flutter build web --release --no-pub` → 成功；
  `dart format` 重跑本次改动文件无额外变更。
