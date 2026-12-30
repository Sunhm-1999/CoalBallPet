// App 内协议 H5 文档页：云存储 / 全能 AI / 智能喂食等服务协议共用同一份实现。
//
// 协议全文随包内置在 `assets/legal/`，由本页在 App 内用 WebView 渲染；不再请求旧
// 域名上的线上页面，避免用户看到仍带旧品牌、旧公司或内部核对附录的历史文本。
//
// 骨架沿用二级页统一的 `HomeDetailFrame`（顶栏标题 + 标准返回键 + 极光底）；文案取
// 跨 feature 共享的 `CommonMessageCatalog`，各 feature 只负责给自己的协议名（标题）。
//
// ⚠ 这不是"用 WebView 冒充原生页面"（AGENTS §49 的边界）：本页承载的就是**协议文档**
// 本身，页头、返回键、加载态、失败兜底都是原生的，WebView 只占内容区。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config/app_config.dart';
import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/common_messages.dart';
import '../widgets/furball_dialog_action.dart';
import '../widgets/home_detail_frame.dart';

import '../theme/pet_typography.dart';

/// 在 App 内打开一份内置协议 H5。
class AgreementH5Page extends StatefulWidget {
  const AgreementH5Page({
    required this.title,
    required this.assetPath,
    this.language = AppLanguage.chinese,
    super.key,
  });

  /// 顶栏标题（协议名，由各 feature 的文案目录给，语言不会串）。
  final String title;

  /// 内置协议文件路径（如 `assets/legal/cloud-storage-service-agreement.html`）。
  final String assetPath;

  /// 页面文案语言（顶栏返回键读屏、加载失败提示与兜底出口）。
  final AppLanguage language;

  @override
  State<AgreementH5Page> createState() => _AgreementH5PageState();
}

class _AgreementH5PageState extends State<AgreementH5Page> {
  /// 平台有没有 WebView 实现（Windows / Linux 桌面与单元测试都没有）。
  bool get _webViewSupported => WebViewPlatform.instance != null;

  /// 资源路径有效才值得建 WebView。
  bool get _hasAsset => widget.assetPath.trim().isNotEmpty;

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

  /// 建控制器并发起加载；平台没有 WebView、资源不可用时不建，由 [build] 出兜底态。
  void _create() {
    final assetPath = widget.assetPath.trim();
    if (!_webViewSupported || assetPath.isEmpty) {
      _webView = null;
      _loading = false;
      _failed = true;
      return;
    }
    final controller = WebViewController();
    // 协议文档由本工程内置，允许页面自己的脚本（打印 / 回到顶部按钮）。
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
        ),
      ),
    );
    unawaited(controller.loadFlutterAsset(assetPath));
    _webView = controller;
    _loading = true;
    _failed = false;
    _loadedOnce = false;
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

  /// 没有 WebView 实现 / 资源不可用 / 首屏加载失败：原生兜底态，不白屏。
  Widget _fallback() {
    final messages = _messages;
    final canRetry = _webViewSupported && _hasAsset;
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
          ],
        ),
      ),
    );
  }
}
