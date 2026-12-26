/// 项圈体表温度（设备真实上报值）。
///
/// 数据链路：device-shadow → Kafka `prod.mqtt.v1.device.info` → event_rpc →
/// TDengine `device_telemetry`（项圈体表温度上报）。
/// 只在设备上报时更新，不是实时值；进入页面 / 失败重试时重新拉取即可。
///
/// 接口约定（`GET /furball_home/devices/items/{license}/temperature`，见
/// `codex/api/service_gateway_api.md` 8.24.1）：
/// - `hasData=false`（设备从未上报）时 `celsius=0`、`alarmState=normal`、
///   `reportedAtMilliseconds=0`，UI 必须展示「暂无数据」，不得展示 0 ℃；
/// - `celsius` 是体表温度（摄氏度，保留接口原始精度，只在展示时收敛到 1 位小数）；
/// - `alarmState` 是设备当前告警态，`high` 表示高温告警；设备未上报时是 `normal`；
/// - `reportedAtMilliseconds` 是设备采样时刻（protobuf int64 十进制字符串显式转 int
///   得到），`hasData=false` 时为 0。
final class CollarTemperature {
  const CollarTemperature({
    required this.license,
    required this.hasData,
    required this.celsius,
    required this.alarmState,
    required this.reportedAtMilliseconds,
  });

  /// 设备从未上报过体表温度（接口 `hasData=false`）。
  const CollarTemperature.missing(this.license)
    : hasData = false,
      celsius = 0,
      alarmState = CollarTemperatureAlarmState.normal,
      reportedAtMilliseconds = 0;

  /// 回显的设备物理标识。
  final String license;

  /// 是否已有体表温度上报；为 false 时其余字段无意义，UI 展示「暂无数据」。
  final bool hasData;

  /// 体表温度，单位摄氏度（℃）；`hasData=false` 时为 0。
  final double celsius;

  /// 设备当前告警态；`hasData=false` 时为 [CollarTemperatureAlarmState.normal]。
  final CollarTemperatureAlarmState alarmState;

  /// 设备采样时刻的 Unix 毫秒时间戳（int64 十进制字符串显式转 int 得到）；
  /// `hasData=false` 时为 0。
  final int reportedAtMilliseconds;

  /// 是否处于高温告警（`alarmState=high`）；无数据时恒为 false。
  bool get isHighAlarm =>
      hasData && alarmState == CollarTemperatureAlarmState.high;

  /// 采样时刻（UTC）；无有效采样时间时为 null。
  DateTime? get reportedAt => reportedAtMilliseconds > 0
      ? DateTime.fromMillisecondsSinceEpoch(reportedAtMilliseconds, isUtc: true)
      : null;
}

/// 体表温度的**三档呈现**（客户端按数值 + 服务端告警态折算）。
///
/// 2026-11-25 用户口径（逐字）：「当前体温的数值你应该要根据宠物体温设计成红色
/// 警告、黄色异常和绿色正常」——服务端只下发 `normal` / `high` 两档，展示层再按
/// 数值细分出一档「异常」，颜色语义统一为：
/// * [normal] 正常 → 绿；
/// * [abnormal] 异常（略高或偏低）→ 黄；
/// * [warning] 警告（服务端高温告警，或读数已达 39.6℃ 及以上）→ 红。
enum CollarTemperatureSeverity { normal, abnormal, warning }

/// 宠物正常体表温度区间（℃）：37.5~39.2 视为正常。
const double kCollarTemperatureNormalMin = 37.5;
const double kCollarTemperatureNormalMax = 39.2;

/// 读数达到这一档（℃）即按「红色警告」呈现（服务端 `high` 也直接算警告）。
const double kCollarTemperatureAlarmCelsius = 39.6;

/// 按读数与设备告警态折算三档呈现。
CollarTemperatureSeverity collarTemperatureSeverityOf(
  double celsius, {
  required bool highAlarm,
}) {
  if (highAlarm || celsius >= kCollarTemperatureAlarmCelsius) {
    return CollarTemperatureSeverity.warning;
  }
  if (celsius < kCollarTemperatureNormalMin ||
      celsius > kCollarTemperatureNormalMax) {
    return CollarTemperatureSeverity.abnormal;
  }
  return CollarTemperatureSeverity.normal;
}

/// 设备当前告警态（接口 `alarmState`）。
///
/// 服务端只下发 `normal` / `high` 两档；未识别的取值（含缺省）按 [normal]
/// 处理——接口口径是「`high` 之外都按正常展示」，客户端不因此报契约错误。
enum CollarTemperatureAlarmState { normal, high }

/// 把接口的 `alarmState` 字符串映射为领域枚举（缺省 / 未知一律按 [normal]）。
CollarTemperatureAlarmState collarTemperatureAlarmStateFromApi(String? raw) =>
    raw == 'high'
    ? CollarTemperatureAlarmState.high
    : CollarTemperatureAlarmState.normal;
