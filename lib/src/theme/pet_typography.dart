import 'package:flutter/material.dart';

import 'pet_tokens.dart';

/// 煤球宠物 · 全 App 统一排版系统（**唯一字号 / 字重 / 行高标准**）。
///
/// 字号按 Android / Material 的 sp 习惯收敛为一组固定档位，并设置硬上限：
/// 页面标题最大 22sp、正文 12–16sp、常规数值最大 32sp、整页结果主字最大 36sp。
/// 页面与业务组件只允许选择下面的角色，不再自建字号。
///
/// ## 为什么有这一份
///
/// 2026-11-19 的全量盘点（见 `deliverables/文案与字号统一/`）结论：
/// `lib/src` 里有 40 个有效字号档位、6 档字重、32 档行高、
/// 538 种「字号 × 字重 × 行高」组合；2476 处带字号的 `TextStyle` 里 46.6% 直接写数字，
/// 另有十几套按「这一屏」定义字号的局部表（`FlowType` / `ShopTokens.cssNN` /
/// `PetDailyType` / `PetPolicyStyle` …）。
/// 结果是同一个「页面标题」有 20/w700、20/w800、20/w900 三版，
/// 同一个 12dp 文本有 67 种「字重 × 行高」写法。
///
/// 本文件把「按屏定义」收敛为「按角色定义」：
/// **每个角色只有一套字号 / 字重 / 行高 / 颜色**，页面只挑角色，不写字号。
///
/// ## 字号限制
///
/// 1. 文字一律使用 [PetTextSize] 的档位，不再新增 9 / 9.5 / 10.5 / 12.5 / 13.5 这类
///    夹在档位之间的字号。
/// 2. 最小字号 10sp（只用于角标 / 极小注释），正文不小于 12sp。
/// 3. 标题最大 22sp，顶栏 18sp，分区 16sp，卡片 15sp。
/// 4. 常规数值最大 32sp；只有整页结果页允许用 36sp 的 [PetTextSize.resultHero]。
/// 5. 不关闭系统字号缩放（无障碍），但也不在系统缩放之上再叠全局倍率。
///
/// ## 与 [PetType] 的关系
///
/// * [PetType] 是**历史字号表**（只描述大小，不描述重量与行距），仍在被大量页面引用；
/// * [PetTypography] 是**角色表**（大小 + 重量 + 行距 + 颜色一次给全），新代码一律用这一份；
/// * 迁移期两者并存：每迁完一个页面，就把该页的 `fontSize:` / `fontWeight:` / `height:`
///   三行换成对应的 `PetTypography.xxx`。[PetType] 的取值已与本文档同步。
///
/// ## 用法
///
/// ```dart
/// Text('今日任务', style: PetTypography.section)
/// Text('删除', style: PetTypography.label.copyWith(color: PetColors.danger))
/// Text('我的订单', style: PetTypography.pageTitle)
/// ```
///
/// * 深色 / 图片 / 珊瑚底上的文字：用 `copyWith(color: …)` 换色，**不要**另调字号；
/// * 数字 / 金额：用 [number] 系列，不要用 [pageTitle] 凑；
/// * 只有一个颜色不同的场景，禁止复制整份 `TextStyle`。
///
/// ## 规范（与 `deliverables/文案与字号统一/统一规范与落地计划.md` 同步）
///
/// | 角色 | 字号 | 字重 | 行高 |
/// | --- | --- | --- | --- |
/// | display | 28 | w700 | 1.2 |
/// | resultHero | 36 | w700 | 1.2 |
/// | page | 22 | w700 | 1.2 |
/// | pageTitle | 18 | w700 | 1.2 |
/// | section | 16 | w600 | 1.35 |
/// | cardTitle | 15 | w600 | 1.35 |
/// | bodyLarge | 16 | w500 | 1.5 |
/// | body | 14 | w400 | 1.5 |
/// | label | 12 | w500 | 1.2 |
/// | button | 14 | w700 | 1.2 |
/// | caption | 12 | w400 | 1.5 |
/// | micro | 10 | w500 | 1.2 |
/// | numberHero | 32 | w700 | 1.0 |
/// | numberLarge | 24 | w700 | 1.0 |
/// | number | 20 | w700 | 1.0 |
/// | numberSmall | 16 | w700 | 1.0 |
abstract final class PetTextSize {
  /// 欢迎页 / 主视觉大标题。
  static const display = 28.0;

  /// 结果页主字：只服务「整页就是一条结果」的场合（整页大「通过」，2026-11-25）。
  /// 上限 36sp，比 [display] 大一档，一个字就能撑住整屏。
  static const resultHero = 36.0;

  /// 一级页面大标题（「我的」等）。
  static const page = 22.0;

  /// 二级页顶栏标题（带返回键的页面）。
  static const pageTitle = 18.0;

  /// 页面内分区标题（「今日任务」「设备设置」）。
  static const section = 16.0;

  /// 卡片 / 列表主标题、入口标题。
  static const cardTitle = 15.0;

  /// 引导句、说明段、正文强调。
  static const bodyLarge = 16.0;

  /// 常规正文、列表副标题。
  static const body = 14.0;

  /// 表单标签、状态胶囊、极小按钮。
  static const label = 12.0;

  /// 主按钮 / 次按钮文字。
  static const button = 14.0;

  /// 辅助说明、时间、次要信息。
  static const caption = 12.0;

  /// 角标、序号、极小注释。
  static const micro = 10.0;

  /// 超大数字（首页余额、收银台）。
  static const numberHero = 32.0;

  /// 大数字（统计卡主数值）。
  static const numberLarge = 24.0;

  /// 中数字（卡片内主数值）。
  static const number = 20.0;

  /// 小数字（行内数值、比分）。
  static const numberSmall = 16.0;
}

/// Android 字号硬限制。
///
/// 与 [PetTextSize] 配套使用：任何新增角色都必须落在这些边界内；
/// 页面里禁止绕过角色表直接写 `fontSize`。
abstract final class PetTextLimits {
  /// 全 App 最小字号（仅角标 / 极小注释）。
  static const min = 10.0;

  /// 正文最小字号。
  static const bodyMin = 12.0;

  /// 正文最大字号。
  static const bodyMax = 16.0;

  /// 页面标题最大字号。
  static const pageTitleMax = 22.0;

  /// 常规数值最大字号。
  static const numberMax = 32.0;

  /// 仅整页结果页可用的主字上限。
  static const heroMax = 36.0;

  /// 全 App 字号绝对上限。
  static const max = heroMax;
}

/// 全 App 只保留 4 档字重。
///
/// * 400：正文；
/// * 500：标签、辅助强调；
/// * 600：标题、按钮；
/// * 700：主标题、数字。
///
/// 历史口径里的 `w500` 并入 [regular]/[medium] 的相邻档，`w900` 一律并入 [heavy]
/// （两者在 Noto / PingFang 上墨色差不到一档，却让"标题感"分裂成三种）。
abstract final class PetTextWeight {
  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const bold = FontWeight.w600;
  static const heavy = FontWeight.w700;
}

/// 全 App 只保留 4 档行高。
///
/// * [single]：单行标题 / 标签 / 数字文本；
/// * [fixed]：纯数字、金额（行盒等于字号，避免数字被行距推开）；
/// * [title]：可能折行的标题、分区标题、卡片标题；
/// * [body]：正文与说明。
abstract final class PetTextHeight {
  static const single = 1.2;
  static const fixed = 1.0;
  static const title = 1.35;
  static const body = 1.5;
}

/// 角色化文字样式：**页面里要写字时，从这里挑一个，不要再写字号**。
///
/// 颜色口径：
/// * 标题与正文 → [PetColors.text]；
/// * 辅助说明 → [PetColors.textSecondary]；
/// * 角标 / 占位 → [PetColors.textTertiary]；
/// * 珊瑚底 / 图片上 → 调用方 `copyWith(color: PetColors.onCoral)`，字号不动。
abstract final class PetTypography {
  /// 欢迎页 / 主视觉大标题（28 / 700 / 1.2）。
  static const display = TextStyle(
    fontSize: PetTextSize.display,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 结果页主字（36 / 700 / 1.2）——整页大「通过」。
  static const resultHero = TextStyle(
    fontSize: PetTextSize.resultHero,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 一级页大标题（22 / 700 / 1.2）。
  static const page = TextStyle(
    fontSize: PetTextSize.page,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 二级页顶栏标题（18 / 700 / 1.2）——全 App 唯一一档，各页头组件都必须用它。
  static const pageTitle = TextStyle(
    fontSize: PetTextSize.pageTitle,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 分区标题（16 / 600 / 1.35）。
  static const section = TextStyle(
    fontSize: PetTextSize.section,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 卡片 / 列表主标题（15 / 600 / 1.35）。
  static const cardTitle = TextStyle(
    fontSize: PetTextSize.cardTitle,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.bold,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 引导句 / 正文强调（16 / 500 / 1.5）。
  static const bodyLarge = TextStyle(
    fontSize: PetTextSize.bodyLarge,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.medium,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 常规正文（14 / 400 / 1.5）。
  static const body = TextStyle(
    fontSize: PetTextSize.body,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.regular,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 表单标签 / 状态胶囊（12 / 500 / 1.2）。
  static const label = TextStyle(
    fontSize: PetTextSize.label,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.medium,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 主按钮 / 次按钮文字（14 / 700 / 1.2）。
  ///
  /// 按钮走 w700 而不是 w600：全 App 自绘按钮（`PetFlatButton` / 3D 面片）一直是
  /// 厚重的 800，按钮是品牌「卡通厚实」观感的一部分，收敛时保留这一档，
  /// 只把字号统一到 14 / 13 / 12 三档。
  ///
  /// 颜色默认取深墨（白底次按钮直接可用）；珊瑚底的主按钮用
  /// `PetTypography.button.copyWith(color: PetColors.onCoral)`，
  /// 或直接走 `PetFlatButton` 的 tone（组件内部已经按 tone 取 [PetFlatButtons.primaryInk]）。
  static const button = TextStyle(
    fontSize: PetTextSize.button,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 辅助说明 / 时间（12 / 400 / 1.5）。
  static const caption = TextStyle(
    fontSize: PetTextSize.caption,
    height: PetTextHeight.body,
    fontWeight: PetTextWeight.regular,
    color: PetColors.textSecondary,
    letterSpacing: 0,
  );

  /// 角标 / 序号 / 极小注释（10 / 500 / 1.2）。
  static const micro = TextStyle(
    fontSize: PetTextSize.micro,
    height: PetTextHeight.single,
    fontWeight: PetTextWeight.medium,
    color: PetColors.textTertiary,
    letterSpacing: 0,
  );

  /// 超大数字（32 / 700 / 1.0）。
  static const numberHero = TextStyle(
    fontSize: PetTextSize.numberHero,
    height: PetTextHeight.fixed,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 大数字（24 / 700 / 1.0）。
  static const numberLarge = TextStyle(
    fontSize: PetTextSize.numberLarge,
    height: PetTextHeight.fixed,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 中数字（20 / 700 / 1.0）。
  static const number = TextStyle(
    fontSize: PetTextSize.number,
    height: PetTextHeight.fixed,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );

  /// 小数字（16 / 700 / 1.0）。
  static const numberSmall = TextStyle(
    fontSize: PetTextSize.numberSmall,
    height: PetTextHeight.fixed,
    fontWeight: PetTextWeight.heavy,
    color: PetColors.text,
    letterSpacing: 0,
  );
}
