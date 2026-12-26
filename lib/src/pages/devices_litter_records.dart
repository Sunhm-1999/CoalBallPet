// 猫砂盆如厕记录页。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_segment_tabs.dart';
import 'devices_common.dart';
import 'devices_collar_pages.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class LitterToiletRecordsPage extends ConsumerStatefulWidget {
  const LitterToiletRecordsPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<LitterToiletRecordsPage> createState() =>
      LitterToiletRecordsPageState();
}

class LitterToiletRecordsPageState
    extends ConsumerState<LitterToiletRecordsPage> {
  /// 演示记录：`kind` 是筛选键（值），其余字段按语言取。
  static const _records =
      <({String kind, String time, String title, String detail, String state})>[
        (
          kind: 'today',
          time: '09:12',
          title: '毛球完成一次如厕',
          detail: '停留 1 分 42 秒 · 体重 18.6 kg',
          state: '正常',
        ),
        (
          kind: 'today',
          time: '06:48',
          title: '清晨如厕',
          detail: '停留 1 分 25 秒 · 体重 18.5 kg',
          state: '正常',
        ),
        (
          kind: 'week',
          time: '昨天',
          title: '晚间如厕',
          detail: '停留 1 分 51 秒 · 体重 18.6 kg',
          state: '正常',
        ),
        (
          kind: 'week',
          time: '周一',
          title: '停留时间略长',
          detail: '停留 3 分 08 秒 · 建议继续观察',
          state: '关注',
        ),
      ];

  /// 英文演示记录：与 [_records] **同序、同 `kind`**，只换展示文案。
  static const _recordsEn =
      <({String kind, String time, String title, String detail, String state})>[
        (
          kind: 'today',
          time: '09:12',
          title: 'Used the litter box',
          detail: 'Stayed 1 min 42 s · 18.6 kg',
          state: 'Normal',
        ),
        (
          kind: 'today',
          time: '06:48',
          title: 'Early morning visit',
          detail: 'Stayed 1 min 25 s · 18.5 kg',
          state: 'Normal',
        ),
        (
          kind: 'week',
          time: 'Yesterday',
          title: 'Evening visit',
          detail: 'Stayed 1 min 51 s · 18.6 kg',
          state: 'Normal',
        ),
        (
          kind: 'week',
          time: 'Mon',
          title: 'Stayed a bit long',
          detail: 'Stayed 3 min 08 s · Keep an eye on it',
          state: 'Watch',
        ),
      ];

  static List<
    ({String kind, String time, String title, String detail, String state})
  >
  _recordsFor(AppLanguage language) =>
      language == AppLanguage.english ? _recordsEn : _records;

  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final records = _recordsFor(messages.language);
    final visible = _filter == 'all'
        ? records
        : records.where((record) => record.kind == _filter).toList();
    return Stack(
      key: const ValueKey('litter-toilet-records-page'),
      children: [
        const Positioned.fill(child: PetAppBackground()),
        Positioned.fill(
          child: ListView(
            key: const ValueKey('litter-toilet-records-scroll'),
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 66, 18, 36),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 17),
                child: Text(
                  messages.litterRecordsIntro,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                  ),
                ),
              ),
              // 2026-11-10 用户口径（逐字）：「你好像进食详情页顶部的今天、昨天、
              // 近 7 天的切换模块还不是那种跟任务中心一样的切换模块，就是那种红色的
              // 按钮」——原来这条是 `DeviceFeatureSegmentedControl`（粉底轨道 +
              // 米白选中片）；换成全 App 唯一的分段控件 [PetSegmentTabs]（玻璃轨道 +
              // 实心珊瑚胶囊选中片，与任务中心分签同源材质、同 44 高度）。
              // 2026-11-11：与喂食记录页同一口径——任务中心皮肤具名构造。
              PetSegmentTabs<String>.taskCenterSkin(
                value: _filter,
                height: 44,
                tabKeyBuilder: (value) =>
                    ValueKey('litter-records-filter-$value'),
                tabs: [
                  ('all', messages.allLabel),
                  ('today', messages.litterFilterToday),
                  ('week', messages.litterFilterLast7Days),
                ],
                onChanged: (value) => setState(() => _filter = value),
              ),
              const SizedBox(height: 13),
              DeviceCarePanel(
                child: Column(
                  children: [
                    for (var index = 0; index < visible.length; index++)
                      _LitterRecordRow(
                        item: visible[index],
                        last: index == visible.length - 1,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: CollarCareHeader(
            title: messages.litterRecordsTitle,
            onBack: widget.onBack,
          ),
        ),
      ],
    );
  }
}

class _LitterRecordRow extends StatelessWidget {
  const _LitterRecordRow({required this.item, required this.last});

  final ({String kind, String time, String title, String detail, String state})
  item;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              item.time,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFFAA6447),
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            item.state,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF548D69),
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}
