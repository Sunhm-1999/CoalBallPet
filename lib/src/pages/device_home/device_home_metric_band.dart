import 'package:flutter/material.dart';

import '../../theme/health_report_tokens.dart';
import '../../theme/pet_typography.dart';

/// 设备主页一条三列状态带的单元格数据（v2 同款）。
final class DeviceHomeMetricData {
  const DeviceHomeMetricData({
    required this.label,
    required this.value,
    this.unit,
  });

  final String label;
  final String value;
  final String? unit;
}

/// 设备主页的三列状态带：白卡 + 1px 发丝线，不加阴影。
///
/// 今日数据与设备状态共用同一条带，避免摄像头 / 猫砂盆在舞台下方留半屏空白。
class DeviceHomeMetricBand extends StatelessWidget {
  const DeviceHomeMetricBand({super.key, required this.cells});

  final List<DeviceHomeMetricData> cells;

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = <Widget>[];
    for (int index = 0; index < cells.length; index++) {
      if (index > 0) {
        children.add(
          Container(width: 0.6, height: 24, color: HealthReportColors.border),
        );
      }
      children.add(Expanded(child: _MetricCell(data: cells[index])));
    }
    return Container(
      height: 52,
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      decoration: BoxDecoration(
        color: HealthReportColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HealthReportColors.homeHairline),
      ),
      child: Row(children: children),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.data});

  final DeviceHomeMetricData data;

  @override
  Widget build(BuildContext context) {
    final String? unit = data.unit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: PetTextSize.micro,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: HealthReportColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: PetTextSize.numberSmall,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: HealthReportColors.homeInk,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (unit != null)
                Text(
                  ' $unit',
                  style: const TextStyle(
                    fontSize: PetTextSize.micro,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: HealthReportColors.textSecondary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
