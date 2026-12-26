// App 内 H5 文档页：专属形象 / 云存储 / 全能 AI 等服务协议共用同一份实现。
//
// 需求方口径 2026-11-28（逐字）：「这些协议都不应该跳转浏览器打开，而是 app 内部拉起
// h5」。因此四个付费面上的协议链接一律 push 本页，由本页在 App 内用 WebView 渲染线上
// H5；跳系统浏览器只作为**兜底出口**（当前平台没有 WebView 实现、或首屏加载失败时），
// 那是"打不开时还有一条路"，不是默认行为。
//
// 骨架沿用二级页统一的 `HomeDetailFrame`（顶栏标题 + 标准返回键 + 极光底），与
// 「名次奖品一览」那张 App 内 H5 页同一套框架；文案取跨 feature 共享的
// `CommonMessageCatalog`，各 feature 只负责给自己的协议名（标题）。
//
// ⚠ 这不是"用 WebView 冒充原生页面"（AGENTS §49 的边界）：本页承载的就是**外部正式
// 协议文档**本身，页头、返回键、加载态、失败兜底都是原生的，WebView 只占内容区。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config/app_config.dart';
import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/common_messages.dart';
import '../widgets/furball_dialog_action.dart';
import '../widgets/furball_toast.dart';
import '../widgets/home_detail_frame.dart';

import '../theme/pet_typography.dart';

/// 在 App 内打开一份线上协议 H5。
class AgreementH5Page extends StatefulWidget {
  const AgreementH5Page({
    required this.title,
    required this.url,
    this.language = AppLanguage.chinese,
    super.key,
  });

  /// 顶栏标题（协议名，由各 feature 的文案目录给，语言不会串）。
  final String title;

  /// 线上 H5 地址（四份协议集中在 `payments/service_agreement_link.dart`）。
  final String url;

  /// 页面文案语言（顶栏返回键读屏、加载失败提示与兜底出口）。
  final AppLanguage language;

  @override
  State<AgreementH5Page> createState() => _AgreementH5PageState();
}

class _AgreementH5PageState extends State<AgreementH5Page> {
  /// 平台有没有 WebView 实现（Windows / Linux 桌面与单元测试都没有）。
  bool get _webViewSupported => WebViewPlatform.instance != null;

  /// 地址可用（非空、能解析出 scheme）才值得建 WebView。
  Uri? get _uri {
    final url = widget.url.trim();
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;
    return uri;
  }

  CommonMessageCatalog get _messages => CommonMessageCatalog(widget.language);

  WebViewController? _webView;
  bool _loading = false;

  /// **首屏**加载失败：整页切兜底态。看过之后再点到坏链接不置这个标志——
  /// 那时用户已经读到协议了，不该把整页换掉（由 WebView 自己表现那次失败）。
  bool _failed = false;

  /// 这一份文档已经成功加载过一次（用来区分「首屏就没打开」与「看过之后又点到坏链接」）。
  bool _loadedOnce = false;

  @override
  void initState() {
    super.initState();
    // initState 里直接建控制器（不 setState：紧接着就会 build 一次）。
    _create();
  }

  /// 建控制器并发起加载；平台没有 WebView、地址不可用时不建，由 [build] 出兜底态。
  void _create() {
    final uri = _uri;
    if (!_webViewSupported || uri == null) {
      _webView = null;
      _loading = false;
      _failed = true;
      return;
    }
    final controller = WebViewController();
    // 协议正文是外部正式文档，允许页面自己的脚本（本工程那两份 HTML 本来就没有 JS，
    // 这里只是不为"以后加过统计脚本的页面"埋坑）；地址只来自四个常量，不接受外部输入。
    unawaited(controller.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(controller.setBackgroundColor(PetColors.canvas));
    unawaited(
      controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _loading = false;
              _loadedOnce = true;
            });
          },
          onWebResourceError: (error) {
            // 只把**主文档**失败当成整页失败；页面里的图片等子资源失败不整页报错。
            if ((error.isForMainFrame ?? true) && mounted) {
              setState(() {
                _loading = false;
                if (!_loadedOnce) _failed = true;
              });
            }
          },
          onNavigationRequest: (request) {
            final target = Uri.tryParse(request.url);
            if (target == null ||
                target.scheme == 'http' ||
                target.scheme == 'https') {
              return NavigationDecision.navigate;
            }
            // 非 http(s)（协议页里的 mailto: / tel: 等）交给系统处理，
            // 别在 WebView 里点出一个打不开的白页。
            unawaited(_openExternally(target));
            return NavigationDecision.prevent;
          },
        ),
      ),
    );
    unawaited(controller.loadRequest(uri));
    _webView = controller;
    _loading = true;
    _failed = false;
    _loadedOnce = false;
  }

  /// 兜底出口：交给系统浏览器 / 系统邮件等外部应用。
  Future<void> _openExternally(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showFurballToast(context, message: _messages.documentOpenFailed);
      }
    } on Object {
      if (mounted) {
        showFurballToast(context, message: _messages.documentOpenFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final webView = _webView;
    return HomeDetailFrame(
      title: widget.title,
      messages: HomeMessageCatalog(widget.language),
      child: webView == null || _failed
          ? _fallback()
          : Stack(
              children: [
                Positioned.fill(
                  child: WebViewWidget(
                    key: const ValueKey('agreement-h5-webview'),
                    controller: webView,
                  ),
                ),
                if (_loading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      key: ValueKey('agreement-h5-progress'),
                      minHeight: 2,
                      color: PetColors.coral,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
              ],
            ),
    );
  }

  /// 没有 WebView 实现 / 地址不可用 / 首屏加载失败：原生兜底态，不白屏。
  Widget _fallback() {
    final messages = _messages;
    final uri = _uri;
    final canRetry = _webViewSupported && uri != null;
    return Center(
      key: const ValueKey('agreement-h5-fallback'),
      child: Padding(
        padding: const EdgeInsets.all(PetSpacing.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ComicIcon(
              LucideIcons.cloudOff,
              size: 40,
              color: PetColors.textTertiary,
            ),
            const SizedBox(height: PetSpacing.s3),
            Text(
              _webViewSupported
                  ? messages.documentLoadFailed
                  : messages.documentNoWebViewHint,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.label,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: PetSpacing.s4),
            if (canRetry) ...[
              FurballDialogAction(
                key: const ValueKey('agreement-h5-retry'),
                label: messages.documentRetry,
                primary: true,
                onTap: () => setState(_create),
              ),
              const SizedBox(height: PetSpacing.s2),
            ],
            if (uri != null)
              FurballDialogAction(
                key: const ValueKey('agreement-h5-browser'),
                label: messages.documentOpenInBrowser,
                onTap: () => unawaited(_openExternally(uri)),
              ),
          ],
        ),
      ),
    );
  }
}
