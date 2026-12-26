import 'package:flutter/material.dart';

import '../pages/devices_common_constants.dart';
import '../theme/pet_tokens.dart';
import 'common_messages.dart';

import '../theme/pet_typography.dart';

/// 「云回看对比存储卡」对比表。
///
/// 2026-11-12 第二版（用户口径：「这个宠物影像的表格改完之后更丑了……重新设计
/// 一下」）：上一版把云回看列做成「大块珊瑚渐变表头 + 整列实心浅珊瑚」，在
/// 390dp 宽的手机上读成一条被荧光笔划过的色带，三列文字也被压出
/// 「设备离线看不 / 了」这类断字。这一版按成熟订阅 / 会员对比页的通行做法收敛：
///
/// * 推荐列只保留一枚小珊瑚胶囊表头 + 极浅水洗底，视觉重量落在文案而不是色块；
/// * 列宽 32 / 38 / 34，左右两列各约 110dp；配合 4–6 字短文案，中文档不再断字；
/// * 行间回到一条 8% 暖墨细线（左右内缩 16dp），表头下方同样一条；
/// * 卡面改用暖色发丝边 + 两级暖棕落影（[PetShadows.lookLibraryCard]），与首页
///   卡片同一档质感，不再内联冷灰描边和阴影。
///
/// 文案与行数仍由 [rows] / [messages] 决定，跨页面调用方（云回看落地页、卡回看
/// 云分签、云回看开通页）零改动。
///
/// 2026-11-25 用户口径（逐字）：「你搞错了，我说的是顶部标题云回看的文字的红背景
/// 卡片」——表头那枚「云回看」珊瑚实底胶囊已下线，只留深珊瑚文字；推荐列的浅水洗
/// 竖带保留。表头与行间的 1dp 横线同日删除。
///
/// 2026-11-25 用户口径（逐字）：「里面的绿色文案都要是灰色的」——表头 / 权益名 /
/// 存储卡列这三处次级文字原来取 `textSecondary`（#5F7568，带绿调），统一换成
/// 中性灰 `textNeutral`（#7C7671）；推荐列的深珊瑚字（`guideCoralInk`）与珊瑚胶囊
/// 表头不受影响。
class CloudComparisonTable extends StatelessWidget {
  const CloudComparisonTable({
    super.key,
    this.rows,
    this.cloudLabel,
    this.messages = const CommonMessageCatalog.chinese(),
  });

  /// 对比行内容（权益名 / 云回看表现 / 存储卡表现）；为空时按 [messages]
  /// 的语言取 [defaultCloudComparisonRows]（中文）或 [defaultCloudComparisonRowsEn]。
  final List<CloudComparisonRow>? rows;

  /// 云回看列表头文案；为空时按 [messages] 的语言取默认值。
  final String? cloudLabel;

  /// 表头文案与默认行文案的来源；默认中文（既有调用方输出逐字不变）。
  final CommonMessageCatalog messages;

  /// 默认权益行：云回看落地页 / 云回看开通页通用。
  static const defaultCloudComparisonRows = <CloudComparisonRow>[
    (label: '离线看录像', cloud: '可查看', card: '不可查看'),
    (label: '录像备份', cloud: '损坏也能看', card: '损坏不可查看'),
    (label: '存储空间', cloud: '空间无上限\n录多少存多少', card: '卡容量限制'),
    (label: '存储周期', cloud: '录像可存7-365天', card: '卡容量限制'),
    (label: '录像远程下载', cloud: '支持', card: '不支持'),
  ];

  /// 默认权益行的英文并列表（key 与中文表一一对应，顺序一致）。
  ///
  /// `const` 表不能带运行时语言参数，故与中文表并列 + 用
  /// [defaultRowsFor] 按语言选表（SPEC §2.3）。
  static const defaultCloudComparisonRowsEn = <CloudComparisonRow>[
    (label: 'Offline playback', cloud: 'Available', card: 'Not available'),
    (
      label: 'Recording backup',
      cloud: 'Survives damage',
      card: 'Lost on damage',
    ),
    (
      label: 'Storage',
      cloud: 'No cloud limit\nkeep as much as you record',
      card: 'Limited by card',
    ),
    (label: 'Retention', cloud: 'Keep 7-365 days', card: 'Limited by card'),
    (label: 'Remote download', cloud: 'Supported', card: 'Not supported'),
  ];

  /// 按语言选默认权益行表。
  static List<CloudComparisonRow> defaultRowsFor(
    CommonMessageCatalog messages,
  ) => messages.isEnglish
      ? defaultCloudComparisonRowsEn
      : defaultCloudComparisonRows;

  List<CloudComparisonRow> get _rows => rows ?? defaultRowsFor(messages);

  String get _cloudLabel => cloudLabel ?? messages.cloudTableCloudColumn;

  @override
  Widget build(BuildContext context) {
    final effectiveRows = _rows;
    return DecoratedBox(
      key: const ValueKey('cloud-playback-comparison-table'),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.cloudTableCardBorder),
        boxShadow: PetShadows.lookLibraryCard,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.card - 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CloudTableHeader(cloudLabel: _cloudLabel, messages: messages),
            // 2026-11-25 用户口径（逐字）：「去除下面的介绍卡片里面的很多的横线」
            // ——表头下与每行之间的 1dp 细线（`_TableRule`）全部下线，行与行
            // 只靠推荐列那层浅水洗底与留白区分。
            for (final row in effectiveRows) _CloudTableRow(row: row),
          ],
        ),
      ),
    );
  }
}

/// 表头：左侧权益名、中间一枚珊瑚推荐胶囊、右侧存储卡。
///
/// 推荐列的浅水洗底色从表头一直铺到表尾（见 [_CloudTableRow]），把三列分开，
/// 但不再用整块渐变/实色占据表头，避免色块重量压过正文。
class _CloudTableHeader extends StatelessWidget {
  const _CloudTableHeader({required this.cloudLabel, required this.messages});

  final String cloudLabel;
  final CommonMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 32,
            child: _HeaderLabel(
              label: messages.cloudTableBenefitColumn,
              padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
              alignment: Alignment.centerLeft,
            ),
          ),
          Expanded(
            flex: 38,
            child: ColoredBox(
              color: PetColors.cloudTableColumnTint,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _CloudColumnPill(label: cloudLabel),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 34,
            child: _HeaderLabel(
              label: messages.cloudTableCardColumn,
              padding: const EdgeInsets.fromLTRB(10, 11, 16, 11),
              alignment: Alignment.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// 表头两侧的次级标签：12dp、次级墨色，不参与推荐列的视觉竞争。
class _HeaderLabel extends StatelessWidget {
  const _HeaderLabel({
    required this.label,
    required this.padding,
    required this.alignment,
  });

  final String label;
  final EdgeInsetsGeometry padding;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Align(
        alignment: alignment,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textNeutral,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// 推荐列表头文字。
///
/// 2026-11-25 用户口径（逐字）：「你搞错了，我说的是顶部标题云回看的文字的红
/// 背景卡片」——原来那枚**珊瑚实底 + 白字的胶囊**整块下线，表头「云回看」与两侧
/// 的「权益」「存储卡」一样只留文字；区别只靠深珊瑚色（[PetColors.guideCoralInk]）
/// 与左对齐 / 居中排版。
class _CloudColumnPill extends StatelessWidget {
  const _CloudColumnPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.guideCoralInk,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

class _CloudTableRow extends StatelessWidget {
  const _CloudTableRow({required this.row});

  final CloudComparisonRow row;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 32,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 10, 15),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  row.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textNeutral,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 38,
            // 推荐列：极浅珊瑚水洗铺满整格，5 行连成一条连续竖带。
            child: ColoredBox(
              color: PetColors.cloudTableColumnTint,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 15,
                ),
                child: Center(
                  child: Text(
                    row.cloud,
                    // 3 行只为英文默认表（"No cloud limit\nkeep as much as you
                    // record"）留余量；中文档仍是 1-2 行。
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.guideCoralInk,
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 34,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 15, 16, 15),
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  row.card,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textNeutral,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 对比表行模型：权益名 + 云回看表现 + 存储卡表现。
typedef CloudComparisonRow = ({String label, String cloud, String card});
