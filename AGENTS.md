# AGENTS.md

本文件是 `my_furball_home` 的常驻开发约定。这个仓库是「煤球宠物」Flutter 工程裁掉文档、工具、测试和开发产物后的换肤副本。后续修改除非用户当次另有说明，都按这里执行。

## 1. 工程速览

- Flutter 应用，Dart 代码在 `lib/`，入口 `lib/main.dart`。
- 目录约定：
  - `lib/src/pages/`：页面，文件名 `*_page.dart`。
  - `lib/src/widgets/`：跨页面复用组件。
  - `lib/src/theme/`：主题与设计 token。
  - `lib/src/app/providers/`：Riverpod Provider。
  - 业务代码按 `lib/src/<feature>/` 分目录。
- 状态管理用 Riverpod，Provider 与命名沿用现有代码。
- 原工程的 `docs/`、`tool/`、`test/`、`codex/`、`codex_log/`、`deliverables/`、`output/` 没有迁入。源码或注释里可能还出现这些旧路径和旧文件名，它们只作历史说明：不要执行、恢复旧工具或旧文档。
- 原发布签名（`*.jks`、`android/key.properties`）没有迁入；不要找旧签名，也不要提交新签名。`android/local.properties`、`.dart_tool/`、`.flutter-plugins-dependencies` 等本地文件由 `flutter pub get` 生成。

## 2. 常用命令和交付标准

- `flutter pub get` 安装/同步依赖。
- `dart format <本次改动的 Dart 文件>`。
- `flutter analyze` 做静态检查。要求 **0 error、不新增 warning**；改动前先看当前输出，了解已有问题。
- 每次开发任务结束后不需要再做一轮静态复核（如复读全量改动、额外派发复核）：按本节完成常规的格式化与静态检查验证即可；用户当次明确要求复核时除外。
- 本仓库不迁移测试，也不以测试为验收：除非用户当次明确要求，不新建 `test/`、不写测试、不运行 `flutter test`。
- 不要通过 `analysis_options.yaml` 或 ignore 注释来掩盖新 warning/error。
- 交付时说明：改了哪些文件、验证命令及结果、哪些没有做真机/模拟器验证。

## 3. 代码、状态与数据

- 依赖注入、跨页面共享状态和异步业务状态统一用 Riverpod；不要新增全局可变单例或手写事件总线，也不要用 `setState` 管理本应归 Riverpod 的状态。
- 只通过 Provider 获取依赖，不在 `build()` 里直接 new Repository / ApiClient；`build()` 中不做网络请求、文件读取、JSON 解析或耗时计算。
- Provider 命名 `xxxProvider`；状态类不可变（字段 final、集合不可变），初始态用 const；复杂异步状态优先 `Notifier` / `AsyncNotifier`。
- 监听用 `ref.watch(provider.select(...))`，事件回调用 `ref.read`；Widget 能 const 就 const。
- 列表用 `ListView.builder` / Sliver 等惰性列表；Timer、Ticker、Stream、滚动控制器要在 dispose 释放。
- 页面通过 Repository / Notifier 取数据，不直接发 HTTP；加载、空、错误、重试状态要显式处理，异步操作保留取消和防过期语义。
- 文件使用 snake_case，页面以 `_page.dart` 结尾，状态/控制器用 `_notifier.dart`，Provider 集合用 `_providers.dart`。
- 页面过大时按职责拆无状态组件、表单、长流程，不使用 `part` 文件。
- 新增组件前先在 `lib/src/widgets/` 和相关 feature 目录搜索；同一同构结构出现两处就抽成共享组件，差异用参数表达。
- 新增第三方依赖前先看现有能力，说明理由；不引入功能重复的依赖。

## 4. 换肤与 UI

- 颜色、字号、字重、圆角、阴影、间距、动画时长等使用 `lib/src/theme/` 的 token；缺 token 先补 token，不在 UI 层硬编码 `Color`、`EdgeInsets` 或动画参数。
- 换肤优先改主题 token 及其页面引用，不顺手重做无关页面。
- 用到 icon 的图标处理，优先从 `flutter_miuix` 的图标资源库中查找（`MiuixIcons.basic`、`MiuixIcons.extended`、`MiuixIcons.os4`）；没有对应图标时，允许使用库外图标。
- 布局保持 320–600 逻辑宽度的可用性：窄屏不溢出、宽屏不拉伸不裁切。大块几何用 `Expanded` / `Flexible` / `AspectRatio` / `LayoutBuilder` 等弹性方案，不按 devicePixelRatio 硬算像素；触控区不小于 44×44 dp。
- 不要通过关闭 `TextScaler`、删除安全区处理、屏蔽 `MediaQuery.disableAnimationsOf` 或删除无障碍语义来换“干净”。
- 优先 `Row` / `Column` + `Expanded` / `Flexible`；叠层才用 `Stack`，换行用 `Wrap`，列表用惰性构建；避免堆不必要的嵌套。
- 图片保持现有 `cacheWidth` / `cacheHeight` / `BoxFit` 语义，不随便拉伸、裁切或换解码尺寸。
- 动画和转场复用现有实现和 token，不改变触发时机、中间帧或最终状态。
- 用户可见文案尽量走现有 message catalog；新增文案保持现有口吻和语言。
- 不用 WebView、iframe 或整页截图冒充原生 Flutter 页面。
- 未要求时不要改变认证、会话、路由返回和权限校验的既有行为；不要为了“演示”放松校验。
- 裁剪功能时把入口、路由、Provider、资源和文案一起清理，避免留死入口、断链或无用资源。

## 5. 修改边界

- 只改和当前任务相关的文件；不覆盖用户已有改动，不做无关格式化、重构或目录搬迁。
- 除非用户明确要求，不要修改本文件。
- 过时或矛盾的历史注释以当前代码和用户要求为准；可以随改动精简，但不要为了“清理”全仓重写注释。
- 保持工作区干净可交付：不留临时脚本、探测文件或截屏产物。

## 6. 开发方式：基于代码迭代，不自动打开 App 截图调试

- 页面改动和其他任务的迭代完善只依赖代码本身：阅读代码、修改代码，并用 `dart format`、`flutter analyze` 等静态检查验证。
- 不要自动启动或打开 App（真机、模拟器、桌面窗口），也不要调用截图、录屏、设备控制（如 Computer Use）做界面调试；不把“打开 App 看一眼”作为默认验证步骤。
- 只有当用户当次明确要求时，才运行 App 或做截图、视觉验证。
- 未实际运行 App 验证时，交付说明中如实写明，不要声称已通过运行或截图确认视觉效果。

## 7. DESIGN.md 记录格式

- `DESIGN.md` 只做全局设计 token 速查，固定为「编号分节 + 两列表格」：`## N. 分组名` 下接 `| 名称 | 值 |` 表。
- 一行只记一个组件 / token：名称列写组件名、token 名或带状态的组件名（如 `输入框错误态描边`），值列写对应数值、token 引用或入口。例如名称列 `页面圆角基准`，值列 `12dp`。
- 只写最终结论，不写分析、复测数据、推导、理由、日期、确认过程、落地说明、试验标记、后续计划或更新记录，也不写「已锁定」之类的状态词。
- 标识符用代码格式；一个值有多个参数时用顿号并列。
- 保持分节顺序和编号不变（源码注释按「DESIGN.md 第 N 节」引用）；规则变化时直接改对应表格行，不追加叙述性段落。

## 8. 提交规范

- 每次提交前加载或阅读 `.agents/skills/git-commit/SKILL.md`，按其中的工作流执行；提交信息遵循 Conventional Commits 1.0.0（`<type>(<scope>): <summary>`）。
- 只暂存与本次改动相关的文件；不提交构建产物、本地配置、签名或密钥，不绕过 hooks，不改写已推送的历史。
- 每修改完一个任务后，自动将本次任务的改动提交 commit，并通过 SSH 推送到远程仓库的当前分支（不使用 HTTPS）。
