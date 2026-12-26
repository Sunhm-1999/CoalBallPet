/// 门店核销二维码载荷解析。
///
/// 门店张贴的核销二维码内容固定为：
/// `furball-home://store-task/check-in?v=1&token=<43 位不透明核销码>`
///
/// 与宠物分享邀请码（`furball-home://pet-share?v=1&invitationCode=...`）保持同一
/// 约定：客户端只按 URI 查询参数读取**一个** `token`，校验 `v=1` 后把 43 个字符
/// 原样提交给服务端，不提交完整 URI、不做 URL decode 后改写大小写或补 `=`。
///
/// 核销码是否属于该门店、是否已使用、任务状态是否允许核销，全部由服务端判定；
/// 客户端解析只负责「这看起来是不是门店核销码」，用于扫码时的即时反馈。
final class StoreTaskCheckInCode {
  const StoreTaskCheckInCode._();

  /// 核销二维码 scheme / host / path（与契约文档 8.26 节一致）。
  static const scheme = 'furball-home';
  static const host = 'store-task';
  static const path = '/check-in';

  /// 不透明核销码：43 位 base64url（与邀请码同规格，32 字节随机数）。
  static final RegExp tokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// 从扫码结果提取核销码；不是合法的门店核销二维码时返回 null。
  static String? tryParse(String rawValue) {
    final uri = Uri.tryParse(rawValue.trim());
    if (uri == null ||
        uri.scheme != scheme ||
        uri.host != host ||
        uri.path != path ||
        uri.queryParameters['v'] != '1') {
      return null;
    }
    final tokens = uri.queryParametersAll['token'];
    if (tokens == null || tokens.length != 1) return null;
    final token = tokens.single;
    return tokenPattern.hasMatch(token) ? token : null;
  }

  /// 组装门店核销二维码载荷（预览数据源、演示二维码与测试共用同一实现）。
  static String buildPayload(String token) =>
      '$scheme://$host$path?v=1&token=$token';
}
