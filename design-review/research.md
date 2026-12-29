# 首页「养宠问答」×「指尖时光」竞品调研与重设计

- 日期：2026-12-29
- 状态：第一轮评审时未改 App 代码；后续决定养宠问答用 A、指尖时光用 B，文案已按 `taste-copywriting` 改写并落到 App，最终版本见 [final-copy.md](final-copy.md)。
- 范围：首页「养宠问答」「指尖时光」两张入口卡；先调研、再设计。
- 视觉评审稿：[打开 `index.html`](index.html)（可切 320 / 390 / 430 宽，可切指尖时光状态文案）
- 对比图：[方案一 vs 现状](exports/before-after.png) · [方案一单独预览](exports/direction-a-390.png) · [方案二单独预览](exports/direction-b-390.png)

> 第 5–6 节记录的是第一轮建议文案；最终落地文案和代码口径以 [final-copy.md](final-copy.md) 为准。

---

## 0. 一句话结论

**两张卡的问题不是“不够多”，而是同时抢：每张卡都在演一个小页面，结果没有主角。**
重设计只做三件事：

1. **首页只做门。** 养宠问答只留毛球 + 一条「问问煤球」；对话、建议问题、追问全部留在问答页。
2. **让时间真的出现。** 指尖时光用日期票根（方案 A）或一周轨道（方案 B），不再用「日历图标 + 标题」代替时间。
3. **两张卡回到同一套骨架。** 白卡、16dp 圆角、18/12 字号、20dp 页边距、15dp 卡间距、整卡一个点击目标；一个偏暖，一个偏蓝，但一眼是同一套系统。

---

## 1. 现状核对

### 1.1 养宠问答入口

- 代码：`lib/src/widgets/home_feature_grid.dart`
  - 卡片外壳与标题行：`:137-217`
  - 自动打字对话预览：`:319-511`（`Timer.periodic(160ms)` + 停 20 tick 后删除，再换下一句）
  - 建议问题：`:513-561`（10sp 文字、28dp 可视高度；外层补 44dp 热区）
  - 卡片入口：整卡 `PetPressable`，内部建议问题是第二组可点击目标。
- 现状视觉：冷蓝极光渐变卡面（`#F2F8FF → #FFFFFF → #DAEBFE`）、40dp 毛球圆角方块、18sp 标题、白色 AI 胶囊、圆形箭头、用户气泡、助手气泡 + 打字点、白底描边建议胶囊。
- 关键数据/配色在 `lib/src/theme/pet_tokens.dart`：
  - `homeEntryAskAuroraStart/Mid/End`：`:1637-1639`
  - `homeEntryAskSoft` / `homeEntryAskDeep`：`:1561-1562`
  - 冷调文字与描边：`:2492-2496`

**问题：**

- 一张首页入口里有 8 个以上的视觉层级（毛球底、标题、AI 标签、箭头、用户气泡、助手思考气泡、输入点、建议胶囊），没有唯一焦点。
- 自动打字是“永远演不完”的低价值动效：用户想读一句也会被改写；`MediaQuery.disableAnimationsOf` 时又退回静态，观感不一致。
- 大量 10sp / 12sp 小字 + 28dp 小胶囊；整卡可点又嵌套 2 个可点胶囊，触控与读屏语义都不够干净。
- 冷蓝大渐变与首页暖白底、白卡、暖色「快乐时光」照片卡不在一个色温；它看起来像“贴进来的广告”，而不是首页自己的卡片。

### 1.2 指尖时光入口

- 代码：`lib/src/widgets/home_fingertip_moments_card.dart:37-84`
- 现状视觉：白卡 + 左侧 64×112 迷你日历（深蓝月份条、24sp 日期）、右侧 18sp 标题 + 12sp 副标题 + 36dp 浅蓝圆底箭头。
- 只依赖 `careTodayProvider` 和月历文案；**没有**展示任何“今天发生了什么 / 下一件是什么”。

**问题：**

- 结构本身没错，但它只是“被放大的列表项”：只说明“这里有一个日历”，没有告诉用户今天、下一件或为什么现在点进去。
- 日历页用深蓝、箭头圆底用浅蓝，视觉重量分散；暖色“小日子”的副标题与冷色界面之间没有物件化的连接。
- 与养宠问答的风格差距大：一边是满信息海报，一边是干净列表项；两张卡同屏时像两个不同产品。

### 1.3 共同问题

- 两张卡没有共同的组件语言：标题同是 18sp，但内边距、圆角语气、强调色、视觉重量全部不同。
- 首页已经有宠物舞台、快捷入口、快乐时光照片卡；两张入口卡继续堆叠信息，会稀释整个“家”的首页焦点。

---

## 2. 调研范围与方法

- **App Store**：2026-12-29 抓取美国区与中国区的商品页、描述与全部公开截图；共整理 22 个宠物相关 App + 6 个跨品类参照（28 个 App）。评分与条数均为公开页面四舍五入值。
- **GitHub**：公开仓库、README、源码与截图；共 8 个仓库（其中 1 个是 AI skill，不是 UI）。
- **查看方式**：先看真实商店截图，再回到产品逻辑；特别关注“入口卡做多少、目的地承接什么、意图与日期如何出现”。
- **限制**：公开截图不等于全部真实页面；部分新品评论量很小，只当界面做法样本，不当“成熟度”证明。所有 App Store 截图仅作内部设计研究，不使用第三方素材进入 App。

实证拼图：

- [问诊 / 问答入口](assets/ask-board.jpg)
- [照护 / 时光入口](assets/timeline-board.jpg)

---

## 3. 竞品观察

### 3.1 问诊 / 问答 / 养宠助手

| 产品（公开评分 · 地区） | 看到的做法 | 判断 |
| --- | --- | --- |
| [Airvet](https://apps.apple.com/us/app/airvet-for-pet-parents/id1448478595)（4.9★ · 1.2 万条） | 首页顶部欢迎视频；下面是 `Video call / Chat` 两行服务卡：标题 + 说明 + 箭头。 | 一个需求一行；视频与文字问诊分清主次。 |
| [Pawp](https://apps.apple.com/us/app/pawp-24-7-vet-pet-care/id1594794194)（4.9★ · 1.6 万条） | 宠物页用 Routine / Visits / Pet Details 分页，下面是可执行的日常清单。 | 首页/档案页可以放“接下来做什么”，不必演对话。 |
| [Dutch](https://apps.apple.com/us/app/dutch-vet-online-vet-24-7/id6745529739)（4.7★ · 1.1 千条） | 注册后直接进入和兽医的消息/视频会话；疗程和处方在会话里。 | 对话是页面级产品，不适合缩成入口预览。 |
| [Chewy](https://apps.apple.com/us/app/chewy-pet-care-pharmacy/id1149449468)（4.9★ · 134.5 万条） | 首页是 Deals、All About Pets、Rx Approvals 等内容卡；健康服务是独立模块。 | 一个模块只讲一件事；内容卡用缩略图 + 短标题。 |
| [Lumsters](https://apps.apple.com/us/app/lumsters-daily-pet-care/id1621861950)（4.6★ · 503 条） | 首页的 `Ask Lumsters AI` 只是一条输入栏；宠物头像环、Today 清单、日记卡分层。 | AI 入口可以是“一条随时可问的栏”。 |
| [小佩宠物](https://apps.apple.com/cn/app/id850263595)（4.8★ · 8.5 万条） | 首页顶部是设备实时画面的大卡，下方才是数据与功能。 | 画面优先的卡，让真实的猫/设备成为主角。 |
| [爱宠医生](https://apps.apple.com/cn/app/id1021849951)（4.9★ · 133 条） | 2×2 彩色服务卡 + 六宫格工具；颜色饱和、入口很多。 | 工具首页有效，但不适合作为我们首页的次级入口。 |
| [好好养宠物](https://apps.apple.com/cn/app/id1627407246)（4.9★ · 3,019 条） | 暖米色插画首页；AI 问答页用一只猫医生和整屏插画承接问题。 | 把角色插画放进问答上下文；AI 是“陪伴”，不是权威徽章。 |
| [木一凹](https://apps.apple.com/cn/app/id6740554558)（4.9★ · 23 条 · 新品） | 粉紫马卡龙色记录卡；AI 助手“猫博士”用一句话代替手工录入。 | 给 AI 固定人格和固定入口；不要和一堆功能并列。 |
| [宠智灵](https://apps.apple.com/cn/app/id6736894659)（4.7★ · 256 条） | 对话页顶部是宠物医生 IP，回答里带建议问题胶囊；首页是功能网格。 | 建议问题属于对话流，不属于首页入口。 |
| [E宠](https://apps.apple.com/cn/app/id743561019)（4.3★ · 3,719 条） | 绿色品牌首页；在线问诊是一条带插画的整宽 banner，下方工具宫格 + 提醒。 | 问诊可以是单条 banner；营销色块不宜长期占首页。 |
| [人人宠](https://apps.apple.com/cn/app/id1079377993)（5.0★ · 10 条 · 小样本） | 橙白医生列表 + 疾病百科；通过“选疾病/选医生”进入问诊。 | 专业信息完整；视觉老旧、信息过长，只作参考。 |

### 3.2 照护 / 记录 / 日历

| 产品（公开评分 · 地区） | 看到的做法 | 判断 |
| --- | --- | --- |
| [11pets](https://apps.apple.com/us/app/11pets-pet-care/id1232470530)（3.3★ · 76 条） | My Pets 卡 + 黄色进度卡；记录按日期标题分组，行内有分类图标。 | 日期分组 + 记录行清晰；撞色的进度卡太像积分任务。 |
| [DogLog](https://apps.apple.com/us/app/doglog-track-your-dogs-life/id1229529595)（4.8★ · 1.4 千条） | 红色顶栏；按日期标题组织活动，照片与文字混排。 | 按天翻的日记感；图标 + 事件 + 时间。红顶栏和密集小图标是旧语言。 |
| [DogNote](https://apps.apple.com/us/app/dognote-pet-journal-walks/id1527756855)（4.7★ · 939 条） | Today 区一张事件 + 照片的卡，下面是按日期分组的记录行；Reminders 是干净列表。 | 卡片负责“今天的一个瞬间”，行负责“其他记录”，层级非常清楚。 |
| [BoopLog](https://apps.apple.com/us/app/booplog-a-simple-pet-journal/id6805765993)（4.8★ · 288 条） | 橄榄奶油底；白纸便签、照片、体重时间轴；几乎不用卡片阴影。 | 暖纸色 + 留白能承载“时光”；更偏个人手帐。 |
| [肥崽](https://apps.apple.com/cn/app/id6456483691)（4.8★ · 610 条） | 暖米白 + 杏橙；漂浮圆角记录卡；【记录】按日期排图文小卡。 | 暖纸色与“小日子”语气天然接近指尖时光；浮动卡片不要堆多。 |
| [宠日常](https://apps.apple.com/cn/app/id1569949561)（4.5★ · 3.6 千条） | 明黄卡通首页；今日 / 账单 / 工具宫格 + 大量图表。 | 工具信息直接；颜色密度过高，不是“家”的入口。 |
| [铲屎官的日常](https://apps.apple.com/cn/app/id1478066726)（4.7★ · 2.4 千条） | 白底首页；小图标网格 + 提醒卡 + 图文文章卡。 | 提醒卡把时间做成最醒目的信息；功能网格太密。 |
| [爪搭搭](https://apps.apple.com/cn/app/id6753718891)（4.8★ · 32 条 · 新品） | 暖黄底；宠物档案 + 日期条 + 日常记录 + 未来计划倒计时卡。 | 用日期条和倒计时把“时间”放上首页；暖黄通栏太重。 |
| [暖爪](https://apps.apple.com/cn/app/id6786173947)（4.1★ · 9 条 · 小样本） | 天空渐变 + 宠物大图 + 当天摘要；另有 2 列功能小卡。 | 宠物真图 + 当天摘要有“我的家”代入感；渐变和功能小卡同时出现很满。 |
| [PetDesk](https://apps.apple.com/us/app/petdesk/id631377773)（4.9★ · 52 万条） | 宠物页有照片卡 + 医疗记录；To Do 页用带插画的主卡，下接清单与进度。 | 照片 + 明确主行动 + 进度，顺序稳定；但医疗/积分体系和我们的照护日历不同。 |

### 3.3 跨品类参照：时间线 / 日历 / 回忆

| 产品 | 做法 | 启发 |
| --- | --- | --- |
| [Apple Journal](https://apps.apple.com/us/app/journal/id6447391597) | 照片拼贴、地点、反思提示卡在顶部推荐；条目用照片 + 短标题 + 正文摘要。 | “建议”本身就是内容卡；回忆不需要密集工具。 |
| [Day One](https://apps.apple.com/us/app/day-one-daily-journal-diary/id1044867788) | 以日期为标题的日志流；On This Day / Daily Prompt 是独立大卡。 | 日期是第一视觉锚点；“那年今日”是天然回访理由。 |
| [TimeTree](https://apps.apple.com/us/app/timetree-shared-calendar/id952578473) | 月历上用颜色区分事件类别，单日事件以色块排列。 | 颜色可以是类别，不是装饰；入口卡不必放整张月历。 |
| [Structured](https://apps.apple.com/us/app/structured-daily-planner-todo/id1499198946) | 纵向时间轴 + 彩色时段块 + 图标；AI 一句话生成当天计划。 | 时间轴最直白，但适合全屏页，不适合首页小卡。 |
| [Finch](https://apps.apple.com/us/app/finch-self-care-pet/id1528595748) | 宠物角色占据首页主视觉，目标卡以白色圆角卡叠在场景上。 | 角色承担情绪与记忆点；不必复制游戏化密度。 |
| [Google Photos](https://apps.apple.com/us/app/google-photos-backup-edit/id962194608) | “Memories”是铺满屏幕的照片，底部压一行标题与日期。 | 照片本身就能承载情绪；正因「快乐时光」已在做，所以「指尖时光」不要再做大图卡。 |

### 3.4 反复出现的 6 个做法

1. **首页只做门，完整对话留在下一页。** Airvet / Lumsters / 宠智灵的入口与对话页分工非常明确。
2. **AI 可以有一个角色，但角色只用一次。** 好好养宠物的猫医生、Finch 的宠物角色、Airvet 的真实兽医视频；不是同时叠徽章 + 气泡 + 箭头。
3. **时间感来自日期结构，不是日历图标。** DogNote / DogLog / Structured / Apple Journal / Day One 都把日期当第一锚点。
4. **记录的情绪来自纸色、照片与留白。** BoopLog / 肥崽 / Day One / Apple Journal；不靠阴影与渐变堆叠。
5. **建议问题是控件，不是装饰。** Vercel Chatbot 做两列 / 横滑大卡并带 hover；LobeChat 做带图标和说明的 ghost row；没有一个是 10sp 小胶囊。
6. **“更少”不等于“空”。** Airvet 有视频，Lumsters 有头像环，好好养宠物有整屏插画，BoopLog 有白纸黑字；每张首页都有一件强主角。

---

## 4. GitHub 对照

star 数与仓库名称为 2026-12-29 抓取结果。

| 仓库 | 它怎么做 | 对我们的意义 |
| --- | --- | --- |
| [vercel/chatbot](https://github.com/vercel/chatbot)（21.1k★） | `components/chat/suggested-actions.tsx`：桌面两列、移动横滑；大号圆角建议卡、逐项入场、hover 浮起。 | 建议问题是真控件：要有足够命中区、完整文案和状态；我们把首页建议收回问答页。 |
| [assistant-ui](https://github.com/assistant-ui/assistant-ui)（13.8k★） | `ThreadPrimitiveSuggestions` 等 suggestion primitives；把建议的渲染、语义与交互拆开。 | 若未来首页必须保留建议，优先使用有标签、按钮语义和加载/禁用态的组件。 |
| [LobeHub](https://github.com/lobehub/lobehub)（87.0k★） | `EmptySuggestions.tsx`：无边框 ghost row，图标 + 标题 + 说明，整行可点，hover 只换底色。 | 低噪音建议不一定非做 pills；整行可点比小胶囊更好用。 |
| [flutter_chat_ui](https://github.com/flyerhq/flutter_chat_ui)（2.4k★） | 气泡、分组、输入状态、空态的一整套聊天组件。 | 完整对话是页面级问题；我们已有自研问答页，不新增依赖，也不在首页复刻一半。 |
| [flutter_timeline](https://github.com/softmarshmallow/flutter-timeline)（395★） | 用 CustomPaint 画时间线连接线、可拖动 indicator 和事件卡。 | 如果以后做完整照护时间线，可以借鉴或使用；首页入口卡只需要“看到时间”。 |
| [mahuaPet](https://github.com/CoderTitan/mahuaPet)（242★） | Flutter 宠物生活记录：日历、每日记录、社区；日历页是黄色摘要卡 + 列表。 | 功能面完整，但视觉密度高、暖黄通栏过重；只当功能清单。 |
| [EinVault](https://github.com/davefatkin/EinVault)（92★） | 自托管宠物照护：Needs attention 卡（头像 + 状态胶囊）、伙伴概览（体重 sparkline）、日记 + 情绪行 + 上传区。 | 紧凑状态胶囊 + 清晰分组可以让信息多的卡不吵；emoji 情绪不照搬。 |
| [oh-my-petcare](https://github.com/idonafraid-create/oh-my-petcare)（6★ · 非 UI） | 给猫狗的 AI 笔记本：同一份记录，给医生看的严肃版，给自己/纪念的温暖版。 | 支持把“指尖时光”当记录/留念；AI 应帮用户整理，而不是在首页冒充医生。 |

---

## 5. 两套方案

### 方案一 · 纸感手账（推荐）

**养宠问答**

- 88dp 毛球 + 72dp 淡蓝光晕（沿用 `ButlerPainter` / 现有角色资产；不做新插画）。
- 标题「养宠问答」18/700；副标题「软便、掉毛、换粮…都问它」12/400。
- 底部一条 52dp 问句条：sparkle +「问问煤球」+ 品牌渐变箭头圆。
- **整卡一个按钮**；不再有 AI 徽章、圆形箭头、气泡、思考点、建议问题胶囊。问答页仍保留「大家都在问」、追问与气泡。
- 去掉自动打字 Timer 与相关 State；入口卡回归无状态展示。

**指尖时光**

- 左侧 84×112dp 可撕日期票根：12sp 月份、32sp 日期、12sp 星期、虚线撕口与两个半圆缺口；暖纸色只出现在这一张物件里。
- 右侧标题 18/700、副标题保持原文、下行 12sp 今日状态（品牌深蓝 + 小圆点），右上 18dp 箭头。
- 以 390dp 宽计，卡片约 184dp / 144dp 高；320dp 下标题区与副标题允许换行，不溢出。
- 状态文案：
  - 今天有记录：`今天记下了 {n} 件照护小事`
  - 今天有安排：`今天有 {n} 件照护安排`
  - 下一件：`下一件 · {M月D日}`
  - 空态：`从今天开始，收下第一件小事`
  - 加载/不可用：不显示，保留 16dp 行高。
- 数据来源可复用照护档案：`entriesOnDay`（记录/计划）、`upcomingAppointments`（下一件）、`calendarDayMarks`（方案 B 的周圆点）。

**取舍**

- 首页的快捷问题（第一次养猫买什么 / 狗狗掉毛严重怎么办）被收回问答页。它们与目的地空态重复，且在首页是 10sp 小字 + 嵌套点击。
- 若产品坚持保留：用 A 的卡，但把 CTA 条换成 2 颗 ≥44dp、12sp 以上的问题胶囊；**不要同时保留 CTA 条与胶囊**。

### 方案二 · 极简留白（备选）

- 养宠问答：40dp 毛球徽标 + 标题 + 现有副标题；底部 52dp 问句条（sparkle +「换粮、软便、掉毛…」+ 箭头）。整卡一个按钮，无建议问题。
- 指尖时光：标题 + 副标题 + 一周轨道（7 个日期格，今天用品牌蓝胶囊高亮；有照护记录的日期下方 4dp 圆点）+ 今日状态。
- 所有强调色回到品牌蓝，不新增暖纸色；更“系统原生”，更偏数据。
- 需要读取当前宠物一周的照护记录；若数据暂未接入，建议用方案 A 的票根 + 今日状态。
- 320dp 宽下今天胶囊约 32dp 宽，布局可容纳但偏紧；需实测。

---

## 6. 规格与设计守则

### 6.1 共享规格

| 项 | 规格 |
| --- | --- |
| 卡面 | `PetColors.surface` 纯白；`PetRadius.card` 16dp；`PetShadows.card`；无渐变/内高光/描边/玻璃 |
| 文字 | 标题 `PetTypography.pageTitle`（18/700）；副标题 `caption`（12/400）；状态行 `label`（12/500） |
| 间距 | 页边距 `PetSizes.pageGutter` 20dp；卡内 16dp；卡间距 `PetSpacing.homeCardStack` 15dp |
| 触控 | 整卡一个点击目标；不嵌套按钮；命中 ≥44dp；毛球、票根、箭头、周轨道全部 `ExcludeSemantics` |
| 动效 | 不加循环打字/闪烁/轮播；沿用现有整卡按压缩放；hover 仅桌面，沿用现有上浮 token；`disableAnimations` 下不产生运动 |
| 布局 | `Row` + `Expanded/Flexible`；文本可换行；不按 devicePixelRatio 算像素；320–600dp 可用 |
| 动效删除 | 删掉 `_AskConversationPreview` 的 Timer 与打字状态；问答页内既有打字点/气泡逻辑不动 |
| 语义 | 整卡 `Semantics(button: true, label: ...)`；Cta 条不作为独立按钮；票根与毛球装饰化 |
| 资源 | 不新增第三方依赖、不新增插画资源；复用现有 `ButlerPainter` / 主题色；票根用简单容器或 CustomPaint |
| 验证 | 实现后按仓库规则 `dart format` + `flutter analyze`（0 error、不新增 warning）；不新增 test 目录、不运行 `flutter test`；不自动启动 App |

交互守则对照：`ui-ux-pro-max` 的触控指南建议 iOS 44pt / Android 48dp、相邻目标 ≥8dp；仓库 `PetSizes.touchTarget = 44dp`。本方案把嵌套点击直接去掉，避免“卡中卡”的目标与语义冲突；Flutter 侧的 `Semantics` 指南与仓库既有 `PetPressable` 语义用法一致。

### 6.2 方案 A 新增 token（建议，尚未写入主题）

| token | 值 |
| --- | --- |
| `homeFingertipTicketStart` | `#FFF9F4` |
| `homeFingertipTicketEnd` | `#FFEFE4` |
| `homeFingertipTicketBorder` | `#F0D9CB` |
| `homeFingertipTicketInk` | `#8A5A42` |
| `homeFingertipTicketDayInk` | `#3F2B21` |

问句条 / 光晕复用 `infoSoft #F2F8FF`、`brandSoft #DAEBFE`、`coral/coralDeep`；不另造品牌色。箭头圆沿用品牌渐变。

### 6.3 文案变更（建议）

- 养宠问答副标题（A）：`软便、掉毛、换粮…都问它`；EN: `Soft stool, shedding, switching food — just ask.`
- 养宠问答 CTA（A/B）：`问问煤球`；EN: `Ask Meiqiu`
- 指尖时光标题 / 副标题不变；新增状态文案见 5.1，并需要同步中英 catalog。
- 建议问题文案保留在问答页 catalog；首页不再直接使用。

---

## 7. 如果确认落地（尚未执行）

预计只改这些地方：

- `lib/src/widgets/home_feature_grid.dart`：重写 `_AskEntryCard` 为方案 A（或 B）；移除自动打字 Timer/State 与建议问题行；必要时保留/删除旧私有常量并清理。
- `lib/src/widgets/home_fingertip_moments_card.dart`：重写为票根 + 标题/副标题 + 动态状态；接入数据（若确认）。
- `lib/src/knowledge_qa/knowledge_qa_messages.dart`：新增副标题/CTA 文案；旧自动打字示例文案若不再使用则清理。
- `lib/src/home/home_messages.dart`：新增指尖时光状态文案（B 方案额外需要周记录点的标签/无障碍说明）。
- `lib/src/theme/pet_tokens.dart`：添加票根 token 与必要的样式常量。
- 不改：其他首页卡片、照护日历页、问答页会话逻辑、设备/认证/路由。

验证方式：`dart format` 本次改动文件、`flutter analyze`（0 error、不新增 warning）；遵循仓库约定不新建测试、不运行 `flutter test`。不会自动启动 App 或截图真机验证；如需要运行/截图，会先征求明确要求。

---

## 8. 来源

App Store（2026-12-29 公开页面）：

- 问诊/问答：[Airvet](https://apps.apple.com/us/app/airvet-for-pet-parents/id1448478595)、[Pawp](https://apps.apple.com/us/app/pawp-24-7-vet-pet-care/id1594794194)、[Dutch](https://apps.apple.com/us/app/dutch-vet-online-vet-24-7/id6745529739)、[Chewy](https://apps.apple.com/us/app/chewy-pet-care-pharmacy/id1149449468)、[Lumsters](https://apps.apple.com/us/app/lumsters-daily-pet-care/id1621861950)、[小佩宠物](https://apps.apple.com/cn/app/id850263595)、[爱宠医生](https://apps.apple.com/cn/app/id1021849951)、[好好养宠物](https://apps.apple.com/cn/app/id1627407246)、[木一凹](https://apps.apple.com/cn/app/id6740554558)、[宠智灵](https://apps.apple.com/cn/app/id6736894659)、[E宠](https://apps.apple.com/cn/app/id743561019)、[人人宠](https://apps.apple.com/cn/app/id1079377993)
- 照护/记录：[11pets](https://apps.apple.com/us/app/11pets-pet-care/id1232470530)、[DogLog](https://apps.apple.com/us/app/doglog-track-your-dogs-life/id1229529595)、[DogNote](https://apps.apple.com/us/app/dognote-pet-journal-walks/id1527756855)、[BoopLog](https://apps.apple.com/us/app/booplog-a-simple-pet-journal/id6805765993)、[肥崽](https://apps.apple.com/cn/app/id6456483691)、[宠日常](https://apps.apple.com/cn/app/id1569949561)、[铲屎官的日常](https://apps.apple.com/cn/app/id1478066726)、[爪搭搭](https://apps.apple.com/cn/app/id6753718891)、[暖爪](https://apps.apple.com/cn/app/id6786173947)、[PetDesk](https://apps.apple.com/us/app/petdesk/id631377773)
- 跨品类：[Apple Journal](https://apps.apple.com/us/app/journal/id6447391597)、[Day One](https://apps.apple.com/us/app/day-one-daily-journal-diary/id1044867788)、[TimeTree](https://apps.apple.com/us/app/timetree-shared-calendar/id952578473)、[Structured](https://apps.apple.com/us/app/structured-daily-planner-todo/id1499198946)、[Finch](https://apps.apple.com/us/app/finch-self-care-pet/id1528595748)、[Google Photos](https://apps.apple.com/us/app/google-photos-backup-edit/id962194608)

GitHub：

- [vercel/chatbot](https://github.com/vercel/chatbot)
- [assistant-ui/assistant-ui](https://github.com/assistant-ui/assistant-ui)
- [lobehub/lobehub](https://github.com/lobehub/lobehub)
- [flyerhq/flutter_chat_ui](https://github.com/flyerhq/flutter_chat_ui)
- [softmarshmallow/flutter-timeline](https://github.com/softmarshmallow/flutter-timeline)
- [CoderTitan/mahuaPet](https://github.com/CoderTitan/mahuaPet)
- [davefatkin/EinVault](https://github.com/davefatkin/EinVault)
- [idonafraid-create/oh-my-petcare](https://github.com/idonafraid-create/oh-my-petcare)

本地代码参考：

- `lib/src/widgets/home_feature_grid.dart`
- `lib/src/widgets/home_fingertip_moments_card.dart`
- `lib/src/theme/pet_tokens.dart`
- `lib/src/theme/pet_typography.dart`
- `lib/src/pages/home_page.dart`
- `lib/src/pet_archive_calendar/care_archive_queries.dart`
