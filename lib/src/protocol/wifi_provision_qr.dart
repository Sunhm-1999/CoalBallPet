import 'dart:convert';

/// Wi-Fi 配网二维码协议（设备扫手机）。
///
/// ```text
/// v=1&n=<SSID>&p=<密码>&i=<绑定码>&c=<两位国家码>&z=<IANA 时区>
/// ```
///
/// 这一层只管**协议本身**：字段集合、百分号编码、长度上限与拼串，不关心值从哪来。
/// 国家码 / 时区的业务口径（手机时区 → 国家码、历史别名归一、SDK 支持的时区范围）
/// 在 `device/device_provision_region.dart`。协议全文见
/// `docs/wifi-provision-qr-protocol.md`，SDK 侧解析实现见
/// `PetCamera_Ram/src/Provision/Pet_wifi_qr.c`。
///
/// 生成时必须逐条对齐 SDK 解析规则：
///
/// * 字段键只允许 `v` / `n` / `p` / `i` / `c` / `z`，出现未知键或重复键整串作废；
/// * `v` / `n` / `p` / `c` / `z` 必填，`i`（绑定码）可选；
/// * 每个值里的字节只允许 RFC 3986 unreserved 原样出现（`A-Z` `a-z` `0-9`
///   `-` `.` `_` `~`），其余字节必须百分号编码——空格只能写 `%20`，不能写 `+`；
/// * `c` 解码后必须是 ISO 3166-1 alpha-2 的两位大写字母，且是正式分配代码
///   （SDK 会转大写并校验代码表，未分配代码返回协议错误）；
/// * `z` 解码后必须是合法 IANA 名称（顶层区域在 SDK 允许范围内），最长 63 字节；
/// * 整串最长 512 字节；`n` / `p` / `i` / `z` 解码后各不超过 63 字节，
///   SSID 另有 32 字节的物理上限。
final class WifiProvisionQrProtocol {
  const WifiProvisionQrProtocol._();

  /// 协议版本，`v` 字段当前唯一取值。
  static const protocolVersion = '1';

  /// 二维码整串上限（SDK `PET_PROVISION_QR_CODE_MAX_LENGTH`）。
  static const maxPayloadBytes = 512;

  /// 单个文本字段解码后的上限（SDK 缓冲区 64 字节，留 1 字节结尾零）。
  static const maxFieldBytes = 63;

  /// SSID 的物理上限（IEEE 802.11，字节）。
  static const maxSsidBytes = 32;

  /// 协议字段键（顺序即拼串顺序：`v` → `n` → `p` → `i`（可选）→ `c` → `z`）。
  static const versionField = 'v';
  static const ssidField = 'n';
  static const passwordField = 'p';
  static const bindCodeField = 'i';
  static const countryField = 'c';
  static const timeZoneField = 'z';

  /// SDK 允许的 IANA 顶层区域（`Region_IsSupportedTimeZoneArea`）。
  static const _supportedTimeZoneAreas = <String>{
    'Africa',
    'America',
    'Antarctica',
    'Arctic',
    'Asia',
    'Atlantic',
    'Australia',
    'Etc',
    'Europe',
    'Indian',
    'Pacific',
  };

  /// IANA 时区字符集（`Region_IsTimeZoneIdValid`）。
  static final _timeZonePattern = RegExp(r'^[A-Za-z0-9/_+\-]+$');

  /// 两位大写国家码。
  static final _countryCodePattern = RegExp(r'^[A-Z]{2}$');

  /// ISO 3166-1 alpha-2 正式分配代码（与 SDK `Pet_region_validation.c` 同一份）。
  static const _isoCountryCodes =
      'ADAEAFAGAIALAMAOAQARASATAUAWAXAZ'
      'BABBBDBEBFBGBHBIBJBLBMBNBOBQBRBSBTBVBWBYBZ'
      'CACCCDCFCGCHCICKCLCMCNCOCRCUCVCWCXCYCZ'
      'DEDJDKDMDODZ'
      'ECEEEGEHERESET'
      'FIFJFKFMFOFR'
      'GAGBGDGEGFGGGHGIGLGMGNGPGQGRGSGTGUGWGY'
      'HKHMHNHRHTHU'
      'IDIEILIMINIOIQIRISIT'
      'JEJMJOJP'
      'KEKGKHKIKMKNKPKRKWKYKZ'
      'LALBLCLILKLRLSLTLULVLY'
      'MAMCMDMEMFMGMHMKMLMMMNMOMPMQMRMSMTMUMVMWMXMYMZ'
      'NANCNENFNGNINLNONPNRNUNZ'
      'OM'
      'PAPEPFPGPHPKPLPMPNPRPSPTPWPY'
      'QA'
      'RERORSRURW'
      'SASBSCSDSESGSHSISJSKSLSMSNSOSRSSSTSVSXSYSZ'
      'TCTDTFTGTHTJTKTLTMTNTOTRTTTVTWTZ'
      'UAUGUMUSUYUZ'
      'VAVCVEVGVIVNVU'
      'WFWS'
      'YEYT'
      'ZAZMZW';

  static const _hexDigits = '0123456789ABCDEF';

  /// 拼出二维码内容；任一字段不合法时返回 `null`。
  ///
  /// [countryCode] / [timeZoneId] 必须是已规范化的值（国家码大写、时区别名已
  /// 归一）：本层只校验语法与代码表，不做归一（归一属于地区口径，见
  /// `DeviceProvisionRegion`）。返回 `null` 表示这组参数凑不出合法二维码，
  /// 调用方按「二维码生成失败」展示，不把半成品交给设备。
  static String? tryBuild({
    required String ssid,
    required String password,
    required String countryCode,
    required String timeZoneId,
    String? bindCode,
  }) {
    if (!_fitsField(ssid, maxBytes: maxSsidBytes)) return null;
    if (!_fitsField(password, allowEmpty: true)) return null;
    if (bindCode != null && !_fitsField(bindCode)) return null;
    if (!isValidCountryCode(countryCode)) return null;
    if (!isValidTimeZoneId(timeZoneId)) return null;

    final fields = <String>[
      '$versionField=$protocolVersion',
      '$ssidField=${encodeValue(ssid)}',
      '$passwordField=${encodeValue(password)}',
      if (bindCode != null) '$bindCodeField=${encodeValue(bindCode)}',
      '$countryField=$countryCode',
      '$timeZoneField=${encodeValue(timeZoneId)}',
    ];
    final payload = fields.join('&');
    return utf8.encode(payload).length <= maxPayloadBytes ? payload : null;
  }

  /// 严格百分号编码：只保留 RFC 3986 unreserved 原样，其余按 UTF-8 字节编码。
  ///
  /// 不能直接用 `Uri.encodeComponent`（它不编码 `!` `*` `'` `(` `)` 等字符，
  /// SDK 会把这些原样字节判成保留字符而拒绝整串）。
  static String encodeValue(String value) {
    final buffer = StringBuffer();
    for (final byte in utf8.encode(value)) {
      if (_isUnreservedByte(byte)) {
        buffer.writeCharCode(byte);
        continue;
      }
      buffer
        ..write('%')
        ..write(_hexDigits[(byte >> 4) & 0x0F])
        ..write(_hexDigits[byte & 0x0F]);
    }
    return buffer.toString();
  }

  /// 两位大写国家码且是 ISO 3166-1 正式分配代码。
  static bool isValidCountryCode(String value) {
    if (!_countryCodePattern.hasMatch(value)) return false;
    return _isIsoCountryCode(value);
  }

  /// IANA 时区名称语法校验（与 SDK `Region_IsTimeZoneIdValid` 同口径）。
  ///
  /// 只校验语法与顶层区域；该时区是否在 SDK 内置规则表里由地区口径判断
  /// （`DeviceProvisionRegion.supportedTimeZoneIds`）。
  static bool isValidTimeZoneId(String value) {
    if (value.isEmpty) return false;
    if (utf8.encode(value).length > maxFieldBytes) return false;
    if (value == 'UTC') return true;
    final segments = value.split('/');
    if (segments.length < 2) return false;
    if (!_supportedTimeZoneAreas.contains(segments.first)) return false;
    for (final segment in segments) {
      if (segment.isEmpty) return false;
    }
    return _timeZonePattern.hasMatch(value);
  }

  /// 字段长度与控制字符校验（SDK 解码后会拒绝控制字符与非规范 UTF-8）。
  static bool _fitsField(
    String value, {
    int maxBytes = maxFieldBytes,
    bool allowEmpty = false,
  }) {
    final bytes = utf8.encode(value);
    if (bytes.isEmpty) return allowEmpty;
    if (bytes.length > maxBytes) return false;
    for (final byte in bytes) {
      if (byte < 0x20 || byte == 0x7F) return false;
    }
    return true;
  }

  /// 判断一个字节是否可以直接原样出现在二维码值里。
  static bool _isUnreservedByte(int byte) =>
      (byte >= 0x30 && byte <= 0x39) || // 0-9
      (byte >= 0x41 && byte <= 0x5A) || // A-Z
      (byte >= 0x61 && byte <= 0x7A) || // a-z
      byte == 0x2D || // -
      byte == 0x2E || // .
      byte == 0x5F || // _
      byte == 0x7E; // ~

  /// 代码是否在 ISO 3166-1 alpha-2 正式列表里。
  ///
  /// 只按偶数偏移逐对比较：直接 `indexOf` 会把相邻两个代码拼接出来的子串
  /// （例如 `AM`+`AO` 交界处的 `MA`）误判成代码。
  static bool _isIsoCountryCode(String value) {
    final first = value.codeUnitAt(0);
    final second = value.codeUnitAt(1);
    for (var index = 0; index + 1 < _isoCountryCodes.length; index += 2) {
      if (_isoCountryCodes.codeUnitAt(index) == first &&
          _isoCountryCodes.codeUnitAt(index + 1) == second) {
        return true;
      }
    }
    return false;
  }
}
