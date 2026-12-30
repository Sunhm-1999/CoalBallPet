// 短期签名媒体地址的「稳定缓存键」出口。
//
// 背景（服务端取证：`furball_home_server/common/utils/objectstorage/client.go`
// 的 `signedDownloadURL` → 腾讯云 COS SDK `GetPresignedURL`）：服务端下发的封面 /
// 头图 / 作品图都是**私有桶短期签名地址**，`q-sign-time` 起点就是该次响应的时刻，
// 因此同一个对象在任何一次响应里都会拿到一串**不同**的 URL。
//
// 而 Flutter 图片缓存的键就是完整 URL（`Image.network` =
// `ResizeImage(NetworkImage(url))`，`NetworkImage.obtainKey` 返回它自己）：
// 于是「切换筛选档 / 重进页面 / 下拉刷新」都会让同一张图重新下载、重新解码，
// 表现为「图片每次都重新加载」，同时把图片缓存堆满同一对象的多份条目
// （默认上限 1000 条 / 100 MiB，见 `ImageCache`）。
//
// 这里把两件事拆开：
// - **请求**仍用完整签名地址（签名必须真实有效，过期就取不到图）；
// - **缓存键**用去掉签名参数后的稳定标识（同一对象恒定不变）。
// 新签名于是命中同一条缓存条目，不再重新取图。
//
// 失效恢复（必须成对使用）：签名过期会让取图失败，而失败条目若留在缓存里，
// `Image` 不会自行重试（同一个 completer 直接回放同一次错误），续签拿到的新签名
// 也会被它挡住。框架只在**它自己的键**上做失效（`NetworkImage` 失效 URL 键、
// `ResizeImage` 失效 `ResizeImageKey`），不一定命中这里的稳定键，所以取图失败后
// 还要用 [evictPetSignedUrlImage] 显式失效一次（幂等）。

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 去掉签名参数后的媒体标识：同一对象的稳定图片缓存键。
///
/// 只删**已知的签名参数**：
/// - 腾讯云 COS：`q-sign-algorithm` / `q-ak` / `q-sign-time` / `q-key-time` /
///   `q-header-list` / `q-url-param-list` / `q-signature`；
/// - COS 合并签名形式：`sign=<url-encoded Authorization>`（仅当值里含 `q-sign-`）；
/// - AWS 风格预签名：`X-Amz-*`。
///
/// 其余查询参数（例如图片处理的 `imageMogr2/...`）**一律保留**：那些参数会改变
/// 实际返回的内容，删掉会把两张不同的图并成一条缓存。
/// 解析不了、没有查询串、或没有任何签名参数时原样返回，保持既有缓存键行为不变。
String petStableMediaIdentity(String url) {
  final value = url.trim();
  if (value.isEmpty) return value;
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasQuery) return value;
  final kept = <String>[];
  var dropped = false;
  for (final part in uri.query.split('&')) {
    if (part.isEmpty) continue;
    final separator = part.indexOf('=');
    final name = separator < 0 ? part : part.substring(0, separator);
    final rawValue = separator < 0 ? '' : part.substring(separator + 1);
    if (_isSignatureParam(name, rawValue)) {
      dropped = true;
      continue;
    }
    kept.add(part);
  }
  // 没有签名参数：整串原样返回（不做任何重编码，避免与既有键产生差异）。
  if (!dropped) return value;
  final buffer = StringBuffer()
    ..write(uri.scheme)
    ..write('://')
    ..write(uri.authority)
    ..write(uri.path);
  if (kept.isNotEmpty) buffer.write('?${kept.join('&')}');
  if (uri.hasFragment) buffer.write('#${uri.fragment}');
  return buffer.toString();
}

/// 已知的签名参数名（小写比较）。
const _signatureParams = <String>{
  'q-sign-algorithm',
  'q-ak',
  'q-sign-time',
  'q-key-time',
  'q-header-list',
  'q-url-param-list',
  'q-signature',
  'x-amz-algorithm',
  'x-amz-credential',
  'x-amz-date',
  'x-amz-expires',
  'x-amz-signedheaders',
  'x-amz-signature',
  'x-amz-security-token',
};

bool _isSignatureParam(String name, String rawValue) {
  final lower = name.trim().toLowerCase();
  if (_signatureParams.contains(lower)) return true;
  // COS 的合并签名形式：`?sign=<编码后的 Authorization>`。只在值确实是签名时删，
  // 避免误删业务上真的叫 sign 的参数。
  return lower == 'sign' && rawValue.toLowerCase().contains('q-sign-');
}

/// 稳定缓存键：只由 [identity] 决定，与签名无关。
@immutable
final class PetSignedImageKey {
  const PetSignedImageKey(this.identity);

  /// 去掉签名参数后的对象标识（见 [petStableMediaIdentity]）。
  final String identity;

  @override
  bool operator ==(Object other) =>
      other is PetSignedImageKey && other.identity == identity;

  @override
  int get hashCode => identity.hashCode;

  @override
  String toString() => 'PetSignedImageKey($identity)';
}

/// 请求用完整签名地址、缓存键用稳定标识的网络图。
///
/// 为什么不用 `NetworkImage`：它的缓存键就是 URL 本身（`obtainKey` 返回 `this`），
/// 签名一变键就变。这里只把「键」与「请求地址」拆开，解码、错误冒泡、监听等语义
/// 全部委托给 `NetworkImage`，行为不变。
final class PetSignedUrlImage extends ImageProvider<PetSignedImageKey> {
  const PetSignedUrlImage({required this.url, required this.cacheIdentity});

  /// 本次请求使用的完整签名地址（必须是最新的签名）。
  final String url;

  /// 稳定缓存标识（见 [petStableMediaIdentity]）。
  final String cacheIdentity;

  @override
  Future<PetSignedImageKey> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<PetSignedImageKey>(PetSignedImageKey(cacheIdentity));

  @override
  ImageStreamCompleter loadImage(
    PetSignedImageKey key,
    ImageDecoderCallback decode,
  ) {
    // 用**完整签名地址**发请求：解码回调原样透传，解码尺寸仍由外层 `ResizeImage`
    // 决定（`ResizeImage` 不允许内层再套 cacheWidth/cacheHeight）。
    final NetworkImage request = NetworkImage(url);
    return request.loadImage(request, decode);
  }

  @override
  bool operator ==(Object other) =>
      other is PetSignedUrlImage &&
      other.url == url &&
      other.cacheIdentity == cacheIdentity;

  @override
  int get hashCode => Object.hash(url, cacheIdentity);

  @override
  String toString() => 'PetSignedUrlImage("$url")';
}

/// 装配带稳定缓存键的网络图 provider。
///
/// [decodeWidth] 走 [ResizeImage]（与 `Image.network(cacheWidth:)` 同一条路径），
/// 保持工程既有口径：只指定一个解码维度、宽高比由引擎保持（AGENTS §25）。
ImageProvider<Object> petSignedUrlImageProvider({
  required String url,
  required String cacheIdentity,
  int? decodeWidth,
}) => ResizeImage.resizeIfNeeded(
  decodeWidth,
  null,
  PetSignedUrlImage(url: url, cacheIdentity: cacheIdentity),
);

/// 该图在图片缓存里的键，与 [petSignedUrlImageProvider] 装配出来的完全一致。
///
/// 之所以可以用 [ImageConfiguration.empty] 取键：本 provider 与 `NetworkImage`、
/// `ResizeImage` 的 `obtainKey` 都不读 configuration（键只由对象标识与解码尺寸决定）。
Future<Object> petSignedUrlImageCacheKey({
  required String url,
  required String cacheIdentity,
  int? decodeWidth,
}) => petSignedUrlImageProvider(
  url: url,
  cacheIdentity: cacheIdentity,
  decodeWidth: decodeWidth,
).obtainKey(ImageConfiguration.empty);

/// 让某个稳定键从图片缓存里失效；返回是否命中并移除。
///
/// 取图失败（签名过期 403、网络失败、解码失败）后**必须**调用：失败条目会一直占着
/// 这个稳定键，续签拿到新签名后也会被同一个失败 completer 挡住（`Image` 不自行重试）。
/// 失效后重新 resolve 才会真正再发一次请求。
Future<bool> evictPetSignedUrlImage({
  required String url,
  required String cacheIdentity,
  int? decodeWidth,
}) async {
  final key = await petSignedUrlImageCacheKey(
    url: url,
    cacheIdentity: cacheIdentity,
    decodeWidth: decodeWidth,
  );
  return PaintingBinding.instance.imageCache.evict(key);
}
